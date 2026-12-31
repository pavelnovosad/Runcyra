import 'dart:async';
import '../cyra/modal_semantics_scope.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import '../common/accessible_visual_encoding.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:share_plus/share_plus.dart';
import '../../localization/app_strings.dart';
import '../../models/training_session.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/privacy/privacy_geofence_service.dart';
import '../../utils/formatters.dart';
import '../map/pace_route_colorizer.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../theme/app_theme.dart';

enum StoryCardAspect { story9x16, square1x1 }

extension StoryCardAspectX on StoryCardAspect {
  String get label {
    switch (this) {
      case StoryCardAspect.story9x16:
        return 'Story 9:16 (IG / TikTok)'.tr();
      case StoryCardAspect.square1x1:
        return 'Square 1:1 (Feed)'.tr();
    }
  }

  double get aspectRatio {
    switch (this) {
      case StoryCardAspect.story9x16:
        return 9 / 16;
      case StoryCardAspect.square1x1:
        return 1.0;
    }
  }
}

enum StoryCardTheme { obsidian, sunset, cyber, sticker }

extension StoryCardThemeX on StoryCardTheme {
  String get label {
    switch (this) {
      case StoryCardTheme.obsidian:
        return 'Obsidian';
      case StoryCardTheme.sunset:
        return 'Sunset';
      case StoryCardTheme.cyber:
        return 'Cyber';
      case StoryCardTheme.sticker:
        return 'Sticker';
    }
  }

  Color get backgroundColor {
    switch (this) {
      case StoryCardTheme.obsidian:
        return const Color(0xFF101012);
      case StoryCardTheme.sunset:
        return const Color(0xFF180A14);
      case StoryCardTheme.cyber:
        return const Color(0xFF070F1E);
      case StoryCardTheme.sticker:
        return Colors.transparent;
    }
  }

  Color get accentColor {
    switch (this) {
      case StoryCardTheme.obsidian:
        return const Color(0xFF38BDF8);
      case StoryCardTheme.sunset:
        return const Color(0xFFFF5E3A);
      case StoryCardTheme.cyber:
        return const Color(0xFF5AC8FA);
      case StoryCardTheme.sticker:
        return const Color(0xFF38BDF8);
    }
  }

  Color get secondaryAccent {
    switch (this) {
      case StoryCardTheme.obsidian:
        return const Color(0xFF818CF8);
      case StoryCardTheme.sunset:
        return const Color(0xFFFF9F0A);
      case StoryCardTheme.cyber:
        return const Color(0xFF30D158);
      case StoryCardTheme.sticker:
        return const Color(0xFFFF5E3A);
    }
  }
}

/// A luxury NRC / Strava style Finisher Story Card Generator.
/// Allows exporting and sharing 9:16 Stories and 1:1 Feed cards with GPS route silhouette,
/// Apple Frosted Glass metrics, and native system sharing.
class RunFinisherStoryShareModal extends StatefulWidget {
  final TrainingSession session;
  final String? shoeName;

  const RunFinisherStoryShareModal({
    super.key,
    required this.session,
    this.shoeName,
  });

  static void show(
    BuildContext context,
    TrainingSession session, {
    String? shoeName,
  }) {
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Run finisher share card'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          RunFinisherStoryShareModal(session: session, shoeName: shoeName),
    );
  }

  @override
  State<RunFinisherStoryShareModal> createState() =>
      _RunFinisherStoryShareModalState();
}

class _RunFinisherStoryShareModalState
    extends State<RunFinisherStoryShareModal> {
  static const MethodChannel _galleryChannel = MethodChannel('runcyra/gallery');

  final GlobalKey _cardRepaintKey = GlobalKey();
  StoryCardAspect _selectedAspect = StoryCardAspect.story9x16;
  StoryCardTheme _selectedTheme = StoryCardTheme.sunset;
  bool _isSharing = false;
  bool _isSavingToGallery = false;
  Uint8List? _backgroundPhotoBytes;
  bool _usePaceColors = true;
  late final double? _cachedMedianSample;
  List<LatLng>? _cachedDownsampledRoute;

  List<LatLng>? _computeMaskedDownsampledRoute() {
    final rawRoute = widget.session.route;
    if (rawRoute == null) return null;
    final maskedRoute = PrivacyGeofenceService.instance
        .maskPolylineForExport(
          rawRoute
              .map((p) => ll.LatLng(p.latitude, p.longitude))
              .toList(growable: false),
        )
        .map((p) => LatLng(latitude: p.latitude, longitude: p.longitude))
        .toList(growable: false);
    return _downsampleRoute(maskedRoute.isNotEmpty ? maskedRoute : null, 220);
  }

  Future<void> _initMaskedRoute() async {
    await PrivacyGeofenceService.instance.init();
    if (!mounted) return;
    setState(() {
      _cachedDownsampledRoute = _computeMaskedDownsampledRoute();
    });
  }

  @override
  void initState() {
    super.initState();
    final isCycling = widget.session.activityType.isCyclingLike;
    final samples = isCycling
        ? widget.session.speedBySecond
        : widget.session.paceBySecond;
    _cachedMedianSample = PaceRouteColorizer.computeMedianSample(
      samples,
      isCycling: isCycling,
    );
    if (PrivacyGeofenceService.instance.isInitialized) {
      _cachedDownsampledRoute = _computeMaskedDownsampledRoute();
    } else {
      unawaited(_initMaskedRoute());
    }
  }

  static List<LatLng>? _downsampleRoute(List<LatLng>? route, int maxPoints) {
    if (route == null || route.length <= maxPoints) return route;
    final stride = (route.length - 1) / (maxPoints - 1);
    final sampled = <LatLng>[];
    for (var i = 0; i < maxPoints - 1; i++) {
      sampled.add(route[(i * stride).round()]);
    }
    sampled.add(route.last);
    return sampled;
  }

  bool get _hasPaceRouteData => _cachedMedianSample != null;

  Future<Uint8List> _captureCardPngBytes() async {
    final boundary =
        _cardRepaintKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('Card canvas is not ready yet'.tr());
    }

    // High-resolution Retina export (3.0x pixel ratio for crisp 1080px PNG / transparent sticker)
    final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );

    if (byteData == null) {
      throw Exception('Failed to encode PNG'.tr());
    }
    return byteData.buffer.asUint8List();
  }

  Future<void> _pickBackgroundPhoto() async {
    HapticService.selection();
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2160,
        imageQuality: 92,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _backgroundPhotoBytes = bytes;
        if (_selectedTheme == StoryCardTheme.sticker) {
          _selectedTheme = StoryCardTheme.obsidian;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Failed to load photo: {error}'.tr().replaceAll(
            '{error}',
            '$e',
          ),
          backgroundColor: const Color(0xFFFF453A),
        ),
      );
    }
  }

  Future<void> _saveToGallery() async {
    if (_isSavingToGallery || _isSharing) return;
    setState(() => _isSavingToGallery = true);
    HapticService.medium();

    try {
      final pngBytes = await _captureCardPngBytes();
      final message = await _galleryChannel.invokeMethod<String>(
        'saveImageToGallery',
        {'bytes': pngBytes},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: message ?? 'Card saved to Photos.'.tr(),
          backgroundColor: const Color(0xFF30D158),
        ),
      );
    } on MissingPluginException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message:
              'Saving to Photos requires an iOS/Android device — use Share.'
                  .tr(),
          backgroundColor: const Color(0xFFFF9F0A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Error saving to Photos: {error}'.tr().replaceAll(
            '{error}',
            '$e',
          ),
          backgroundColor: const Color(0xFFFF453A),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingToGallery = false);
      }
    }
  }

  Future<void> _shareCard() async {
    if (_isSharing || _isSavingToGallery) return;
    setState(() => _isSharing = true);
    HapticService.medium();

    try {
      final pngBytes = await _captureCardPngBytes();
      final suffix = _selectedTheme == StoryCardTheme.sticker
          ? 'sticker'
          : (_selectedAspect == StoryCardAspect.story9x16 ? 'story' : 'post');
      final fileName = 'runcyra_run_${widget.session.id}_$suffix.png';

      final units = UnitPreferencesService.instance;
      final durationStr = _formatDuration(widget.session.duration);
      final paceStr = widget.session.averagePaceSecondsPerKm != null
          ? units.formatPaceSecondsPerKm(
              widget.session.averagePaceSecondsPerKm!,
            )
          : '--:-- ${units.paceUnit}';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(pngBytes, mimeType: 'image/png', name: fileName),
          ],
          text:
              'Today\'s activity on RunCyra: {dist} in {duration} (pace {pace})'
                  .tr()
                  .replaceAll(
                    '{dist}',
                    units.formatDistance(widget.session.distance, decimals: 2),
                  )
                  .replaceAll('{duration}', durationStr)
                  .replaceAll('{pace}', paceStr),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Share error: {error}'.tr().replaceAll('{error}', '$e'),
            backgroundColor: const Color(0xFFFF453A),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  String _formatDuration(Duration d) =>
      RunCyraFormatters.formatDuration(d, padMinutes: false);

  @override
  Widget build(BuildContext context) {
    final hasPaceData = _hasPaceRouteData;
    final isSticker = _selectedTheme == StoryCardTheme.sticker;

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: const BoxDecoration(
        color: Color(0xFF141416),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SHARE RUN STORY'.tr(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF8E8E93),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: const Text(
                          'Finisher Story & Sticker Studio',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Row 1: Aspect + Photo / Pace Route Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Semantics(
                      role: SemanticsRole.radioGroup,
                      container: true,
                      explicitChildNodes: true,
                      child: Row(
                        children: [
                          _buildAspectOption(
                            StoryCardAspect.story9x16,
                            '9:16 Story',
                          ),
                          _buildAspectOption(
                            StoryCardAspect.square1x1,
                            '1:1 Square'.tr(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildSecondaryPill(
                  icon: _backgroundPhotoBytes != null
                      ? Icons.close_rounded
                      : Icons.photo_library_rounded,
                  label: (_backgroundPhotoBytes != null ? 'No photo' : 'Photo')
                      .tr(context),
                  isActive: _backgroundPhotoBytes != null && !isSticker,
                  onTap: () {
                    if (_backgroundPhotoBytes != null) {
                      HapticService.selection();
                      setState(() => _backgroundPhotoBytes = null);
                    } else {
                      unawaited(_pickBackgroundPhoto());
                    }
                  },
                ),
                if (hasPaceData) ...[
                  const SizedBox(width: 6),
                  _buildSecondaryPill(
                    icon: Icons.route_rounded,
                    label: 'Pace'.tr(context),
                    isActive: _usePaceColors,
                    onTap: () {
                      HapticService.selection();
                      setState(() => _usePaceColors = !_usePaceColors);
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Row 2: 4 Theme Options (Obsidian / Sunset / Cyber / Sticker)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E22),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Semantics(
                role: SemanticsRole.radioGroup,
                container: true,
                explicitChildNodes: true,
                child: Row(
                  children: StoryCardTheme.values
                      .map((t) {
                        final isSelected = t == _selectedTheme;
                        return Expanded(
                          child: CyraFocusableTap(
                            selected: isSelected,
                            inMutuallyExclusiveGroup: true,
                            onTap: () {
                              HapticService.selection();
                              setState(() => _selectedTheme = t);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  t.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : const Color(0xFF8E8E93),
                                    fontSize: 11,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      })
                      .toList(growable: false),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Interactive Card Preview
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 6,
                ),
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: CustomPaint(
                      painter: isSticker
                          ? const _TransparencyCheckerPainter()
                          : null,
                      child: RepaintBoundary(
                        key: _cardRepaintKey,
                        child: _buildStoryCard(hasPaceData: hasPaceData),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Bottom Action Bar
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
              color: const Color(0xFF18181B),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.8,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  OutlinedButton.icon(
                    style:
                        OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ).copyWith(
                          side: AppTheme.focusableBorderSide(
                            AppTheme.controlBorder,
                          ),
                        ),
                    onPressed: (_isSavingToGallery || _isSharing)
                        ? null
                        : _saveToGallery,
                    icon: _isSavingToGallery
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: Semantics(
                              liveRegion: true,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Loading'.tr(),
                                color: Colors.white,
                              ),
                            ),
                          )
                        : const Icon(Icons.download_rounded, size: 19),
                    label: Text(
                      'Save'.tr(context),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5E3A),
                        foregroundColor: AppTheme.onSurfaceForBackground(
                          const Color(0xFFFF5E3A),
                        ),
                        iconColor: AppTheme.onSurfaceForBackground(
                          const Color(0xFFFF5E3A),
                        ),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ).withDualContrastFocus(),
                      onPressed: (_isSharing || _isSavingToGallery)
                          ? null
                          : _shareCard,
                      icon: _isSharing
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: Semantics(
                                liveRegion: true,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  semanticsLabel: 'Loading'.tr(),
                                  color: AppTheme.onSurfaceForBackground(
                                    const Color(0xFFFF5E3A),
                                  ),
                                ),
                              ),
                            )
                          : const Icon(Icons.share_rounded, size: 19),
                      label: Text(
                        (_isSharing
                                ? 'Preparing PNG...'
                                : (isSticker
                                      ? 'Share sticker'
                                      : 'Share run story'))
                            .tr(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecondaryPill({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      selected: isActive,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isActive
              ? const Color(0xFF38BDF8).withValues(alpha: 0.16)
              : const Color(0xFF1E1E22),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive
                ? const Color(0xFF38BDF8).withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.08),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isActive ? const Color(0xFF38BDF8) : Colors.white70,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isActive ? const Color(0xFF38BDF8) : Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAspectOption(StoryCardAspect aspect, String label) {
    final isSelected = aspect == _selectedAspect;
    return Expanded(
      child: CyraFocusableTap(
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        onTap: () {
          HapticService.selection();
          setState(() => _selectedAspect = aspect);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF8E8E93),
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStoryCard({required bool hasPaceData}) {
    final session = widget.session;
    final theme = _selectedTheme;
    final aspect = _selectedAspect;
    final isSticker = theme == StoryCardTheme.sticker;
    final hasPhoto = !isSticker && _backgroundPhotoBytes != null;
    final isCycling = session.activityType.isCyclingLike;
    final samples = isCycling ? session.speedBySecond : session.paceBySecond;

    final width = aspect == StoryCardAspect.story9x16 ? 320.0 : 330.0;
    final height = width / aspect.aspectRatio;

    final dateStr = DateFormat(
      'EEEE, d. MMMM y',
      Localizations.maybeLocaleOf(context)?.languageCode ?? 'en',
    ).format(session.dateTime).toUpperCase();
    final timeStr = DateFormat('HH:mm').format(session.dateTime);

    final units = UnitPreferencesService.instance;
    final paceStr = session.averagePaceSecondsPerKm != null
        ? units.formatPaceSecondsPerKm(session.averagePaceSecondsPerKm!)
        : '--:-- ${units.paceUnit}';
    final gapStr = session.averageGapPace != null
        ? units.formatPaceSecondsPerKm(session.averageGapPace! * 60.0)
        : null;
    final cleanShoeName = widget.shoeName?.trim();
    final hasRealShoe = cleanShoeName != null && cleanShoeName.isNotEmpty;

    const stickerShadows = <Shadow>[
      Shadow(color: Colors.black87, blurRadius: 8, offset: Offset(0, 2)),
    ];
    final textShadows = isSticker ? stickerShadows : null;

    final cardContent = Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Brand & Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.accentColor,
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.directions_run_rounded,
                        color: Colors.black,
                        size: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'RUNCYRA',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.0,
                      shadows: textShadows,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isSticker
                        ? Colors.black.withValues(alpha: 0.45)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    session.activityType.displayName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.accentColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      shadows: textShadows,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$dateStr • $timeStr',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isSticker || hasPhoto
                  ? Colors.white.withValues(alpha: 0.85)
                  : const Color(0xFF8E8E93),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
              shadows: textShadows,
            ),
          ),

          // Center Route Silhouette
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Semantics(
                  image: true,
                  label: isCycling
                      ? 'Cycling route silhouette'
                      : 'Running route silhouette',
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      size: Size(width - 40, height * 0.35),
                      painter: _RouteSilhouettePainter(
                        route: _cachedDownsampledRoute,
                        paceSamples: samples,
                        cachedMedian: _cachedMedianSample,
                        isCycling: isCycling,
                        usePaceColors: hasPaceData && _usePaceColors,
                        strokeColor: theme.accentColor,
                        glowColor: theme.secondaryAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          if (hasPaceData && _usePaceColors) ...[
            const Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: [
                AccessibleLegendItem(
                  swatch: VisualStrokeSwatch(
                    color: PaceRouteColorizer.easyColor,
                    pattern: VisualStrokePattern.dotted,
                    width: 18,
                    height: 9,
                    strokeWidth: 2.0,
                  ),
                  label: 'Easy',
                  textStyle: TextStyle(
                    color: Colors.white70,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AccessibleLegendItem(
                  swatch: VisualStrokeSwatch(
                    color: PaceRouteColorizer.steadyColor,
                    pattern: VisualStrokePattern.dashed,
                    width: 18,
                    height: 9,
                    strokeWidth: 2.0,
                  ),
                  label: 'Steady',
                  textStyle: TextStyle(
                    color: Colors.white70,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AccessibleLegendItem(
                  swatch: VisualStrokeSwatch(
                    color: PaceRouteColorizer.tempoColor,
                    pattern: VisualStrokePattern.dashDot,
                    width: 18,
                    height: 9,
                    strokeWidth: 2.0,
                  ),
                  label: 'Tempo',
                  textStyle: TextStyle(
                    color: Colors.white70,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AccessibleLegendItem(
                  swatch: VisualStrokeSwatch(
                    color: PaceRouteColorizer.fastColor,
                    pattern: VisualStrokePattern.solid,
                    width: 18,
                    height: 9,
                    strokeWidth: 2.4,
                  ),
                  label: 'Fast',
                  textStyle: TextStyle(
                    color: Colors.white70,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],

          // Main Tabular Telemetry
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DISTANCE'.tr(context),
                style: TextStyle(
                  color: isSticker || hasPhoto
                      ? Colors.white.withValues(alpha: 0.8)
                      : const Color(0xFF8E8E93),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  shadows: textShadows,
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      units
                          .distanceInPreferredUnit(session.distance)
                          .toStringAsFixed(2),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.5,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                        shadows: textShadows,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      units.distanceUnit,
                      style: TextStyle(
                        color: isSticker || hasPhoto
                            ? Colors.white.withValues(alpha: 0.85)
                            : const Color(0xFF8E8E93),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        shadows: textShadows,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Metrics 4-Col Grid
              Row(
                children: [
                  Expanded(
                    child: _buildStoryMetric(
                      'TIME'.tr(context),
                      _formatDuration(session.duration),
                      shadows: textShadows,
                      brightLabel: isSticker || hasPhoto,
                    ),
                  ),
                  Expanded(
                    child: _buildStoryMetric(
                      'PACE'.tr(context),
                      paceStr,
                      shadows: textShadows,
                      brightLabel: isSticker || hasPhoto,
                    ),
                  ),
                  Expanded(
                    child: _buildStoryMetric(
                      'ELEVATION'.tr(context),
                      '+${(session.elevationGain ?? 0).toStringAsFixed(0)} m',
                      shadows: textShadows,
                      brightLabel: isSticker || hasPhoto,
                    ),
                  ),
                  Expanded(
                    child: _buildStoryMetric(
                      gapStr != null ? 'GAP' : 'HR'.tr(context),
                      gapStr ??
                          (session.averageHeartRate != null
                              ? '${session.averageHeartRate!.round()} bpm'
                              : '— bpm'),
                      shadows: textShadows,
                      brightLabel: isSticker || hasPhoto,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Footer: Real Shoe or Activity Title & Hashtag
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          hasRealShoe
                              ? Icons.snowshoeing_rounded
                              : Icons.timeline_rounded,
                          size: 13,
                          color: isSticker || hasPhoto
                              ? Colors.white.withValues(alpha: 0.85)
                              : const Color(0xFF8E8E93),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            hasRealShoe ? cleanShoeName : session.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isSticker || hasPhoto
                                  ? Colors.white.withValues(alpha: 0.88)
                                  : const Color(0xFF8E8E93),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              shadows: textShadows,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '#RUNCYRA',
                    style: TextStyle(
                      color: theme.accentColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      shadows: textShadows,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    if (isSticker) {
      return SizedBox(width: width, height: height, child: cardContent);
    }

    if (hasPhoto) {
      return SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(
                _backgroundPhotoBytes!,
                fit: BoxFit.cover,
                cacheWidth: 1080,
                excludeFromSemantics: true,
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.48),
                      Colors.black.withValues(alpha: 0.22),
                      Colors.black.withValues(alpha: 0.84),
                    ],
                  ),
                ),
              ),
              cardContent,
            ],
          ),
        ),
      );
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            theme.backgroundColor,
            theme.backgroundColor.withValues(alpha: 0.92),
            theme.accentColor.withValues(alpha: 0.12),
          ],
        ),
      ),
      child: cardContent,
    );
  }

  Widget _buildStoryMetric(
    String label,
    String value, {
    List<Shadow>? shadows,
    bool brightLabel = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: brightLabel
                ? Colors.white.withValues(alpha: 0.8)
                : const Color(0xFF8E8E93),
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            shadows: shadows,
          ),
        ),
        const SizedBox(height: 2),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
              shadows: shadows,
            ),
          ),
        ),
      ],
    );
  }
}

class _TransparencyCheckerPainter extends CustomPainter {
  const _TransparencyCheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 12.0;
    final dark = Paint()..color = const Color(0xFF1A1A1D);
    final light = Paint()..color = const Color(0xFF26262B);
    canvas.drawRect(Offset.zero & size, dark);
    for (double y = 0; y < size.height; y += cell) {
      final row = (y ~/ cell).isOdd;
      for (double x = 0; x < size.width; x += cell) {
        final col = (x ~/ cell).isOdd;
        if (row != col) {
          canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), light);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TransparencyCheckerPainter oldDelegate) =>
      false;
}

/// Custom painter that scales and centers GPS coordinates into a sleek
/// minimalist neon glowing runner silhouette (optionally pace-colored).
class _RouteSilhouettePainter extends CustomPainter {
  final List<LatLng>? route;
  final List<double>? paceSamples;
  final double? cachedMedian;
  final bool isCycling;
  final bool usePaceColors;
  final Color strokeColor;
  final Color glowColor;

  _RouteSilhouettePainter({
    required this.route,
    this.paceSamples,
    this.cachedMedian,
    this.isCycling = false,
    this.usePaceColors = false,
    required this.strokeColor,
    required this.glowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pts = route;
    if (pts == null || pts.length < 2) {
      _paintFallbackPulse(canvas, size);
      return;
    }

    double minLat = 90.0, maxLat = -90.0;
    double minLng = 180.0, maxLng = -180.0;

    for (final pt in pts) {
      if (pt.latitude < minLat) minLat = pt.latitude;
      if (pt.latitude > maxLat) maxLat = pt.latitude;
      if (pt.longitude < minLng) minLng = pt.longitude;
      if (pt.longitude > maxLng) maxLng = pt.longitude;
    }

    final midLat = (minLat + maxLat) / 2.0;
    final cosLat = math.cos(midLat * math.pi / 180.0).clamp(0.2, 1.0);
    final dLat = maxLat - minLat;
    final dLngScaled = (maxLng - minLng) * cosLat;

    if (dLat <= 0.0001 && dLngScaled <= 0.0001) {
      _paintFallbackPulse(canvas, size);
      return;
    }

    // Preserve aspect ratio inside size with cos(lat) meridian scaling
    const padding = 20.0;
    final availWidth = size.width - (padding * 2);
    final availHeight = size.height - (padding * 2);

    final scaleX = availWidth / (dLngScaled > 0 ? dLngScaled : 0.001);
    final scaleY = availHeight / (dLat > 0 ? dLat : 0.001);
    final scale = math.min(scaleX, scaleY);

    final offsetX = padding + ((availWidth - (dLngScaled * scale)) / 2);
    final offsetY = padding + ((availHeight - (dLat * scale)) / 2);

    Offset toCanvas(LatLng pt) {
      final x = offsetX + (((pt.longitude - minLng) * cosLat) * scale);
      final y = offsetY + ((maxLat - pt.latitude) * scale);
      return Offset(x, y);
    }

    final canvasPoints = pts.map(toCanvas).toList(growable: false);
    final samples = paceSamples;
    final median = usePaceColors && samples != null
        ? (cachedMedian ??
              PaceRouteColorizer.computeMedianSample(
                samples,
                isCycling: isCycling,
              ))
        : null;

    if (median != null && samples != null) {
      final segCount = canvasPoints.length - 1;
      var currentBucket = PaceRouteBucket.steady;
      final glowPaint = Paint()
        ..strokeWidth = 7.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final corePaint = Paint()
        ..strokeWidth = 3.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      PaceRouteBucket? runBucket;
      Path? runPath;
      void flushRun() {
        if (runBucket == null || runPath == null) return;
        final segColor = PaceRouteColorizer.colorForBucket(runBucket);
        final strokePattern = switch (runBucket) {
          PaceRouteBucket.easy => VisualStrokePattern.dotted,
          PaceRouteBucket.steady => VisualStrokePattern.dashed,
          PaceRouteBucket.tempo => VisualStrokePattern.dashDot,
          PaceRouteBucket.fast => VisualStrokePattern.solid,
        };
        glowPaint.color = segColor.withValues(alpha: 0.30);
        corePaint.color = segColor;
        corePaint.strokeWidth = runBucket == PaceRouteBucket.fast ? 3.8 : 3.0;
        canvas.drawPath(runPath, glowPaint);
        drawPatternedPath(canvas, runPath, corePaint, strokePattern);
      }

      for (var i = 0; i < segCount; i++) {
        final sampleIdx = segCount <= 1
            ? 0
            : ((i * (samples.length - 1)) / (segCount - 1)).round().clamp(
                0,
                samples.length - 1,
              );
        final bucket =
            PaceRouteColorizer.bucketForSample(
              samples[sampleIdx],
              median,
              isCycling: isCycling,
            ) ??
            currentBucket;
        currentBucket = bucket;
        final a = canvasPoints[i];
        final b = canvasPoints[i + 1];
        if (bucket != runBucket || runPath == null) {
          flushRun();
          runBucket = bucket;
          runPath = Path()..moveTo(a.dx, a.dy);
        }
        runPath.lineTo(b.dx, b.dy);
      }
      flushRun();
    } else {
      final path = Path()..moveTo(canvasPoints.first.dx, canvasPoints.first.dy);
      for (int i = 1; i < canvasPoints.length; i++) {
        path.lineTo(canvasPoints[i].dx, canvasPoints[i].dy);
      }

      final glowPaint = Paint()
        ..color = glowColor.withValues(alpha: 0.35)
        ..strokeWidth = 7.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, glowPaint);

      final corePaint = Paint()
        ..color = strokeColor
        ..strokeWidth = 2.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, corePaint);
    }

    // Start & Finish Pins
    final startOffset = canvasPoints.first;
    final endOffset = canvasPoints.last;
    canvas.drawCircle(
      startOffset,
      4.5,
      Paint()..color = const Color(0xFF30D158),
    );
    canvas.drawCircle(endOffset, 5.5, Paint()..color = strokeColor);
    canvas.drawCircle(endOffset, 2.5, Paint()..color = Colors.white);
  }

  void _paintFallbackPulse(Canvas canvas, Size size) {
    final wavePaint = Paint()
      ..color = strokeColor.withValues(alpha: 0.7)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final midY = size.height / 2;
    path.moveTo(10, midY);
    for (double x = 10; x < size.width - 10; x += 5) {
      final y = midY + math.sin((x / 20.0) * math.pi) * 16.0;
      path.lineTo(x, y);
    }
    canvas.drawPath(path, wavePaint);
  }

  @override
  bool shouldRepaint(covariant _RouteSilhouettePainter oldDelegate) {
    return oldDelegate.route != route ||
        oldDelegate.paceSamples != paceSamples ||
        oldDelegate.cachedMedian != cachedMedian ||
        oldDelegate.isCycling != isCycling ||
        oldDelegate.usePaceColors != usePaceColors ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.glowColor != glowColor;
  }
}
