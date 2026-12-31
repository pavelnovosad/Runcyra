import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../../localization/app_strings.dart';
import '../../models/training_plan.dart';
import '../../services/garmin/garmin_auth_service.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/sync/wearable_workout_sync_service.dart';
import '../../theme/app_theme.dart';
import '../cyra/cyra_badge.dart';
import '../cyra/cyra_button.dart';
import '../cyra/cyra_modal.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Modal bottom sheet allowing athletes to export and send structured running workouts
/// directly to Garmin, Apple Watch, and other wearable sports watches.
class SendWorkoutToWatchSheet extends StatefulWidget {
  final WearableStructuredWorkout workout;

  const SendWorkoutToWatchSheet({super.key, required this.workout});

  /// Convenience method to open the modal from any screen
  static Future<void> show({
    required BuildContext context,
    required WearableStructuredWorkout workout,
  }) {
    HapticService.selection();
    return CyraModal.showBottomSheet<void>(
      context: context,
      title: 'Send to Watch'.tr(context),
      subtitle: 'Garmin FIT v2 & Apple WorkoutKit'.tr(context),
      child: SendWorkoutToWatchSheet(workout: workout),
    );
  }

  @override
  State<SendWorkoutToWatchSheet> createState() =>
      _SendWorkoutToWatchSheetState();
}

class _SendWorkoutToWatchSheetState extends State<SendWorkoutToWatchSheet> {
  final WearableWorkoutSyncService _syncService =
      WearableWorkoutSyncService.instance;
  final GarminAuthService _garminAuth = GarminAuthService.instance;

  WearableDeviceType _selectedDevice = WearableDeviceType.garminConnect;
  bool _isExporting = false;
  bool _isSuccess = false;
  String? _statusMessage;
  bool _showRawJson = false;

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    super.dispose();
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildWorkoutOverviewCard(),
          const SizedBox(height: 14),
          _buildDeviceSelector(),
          const SizedBox(height: 14),
          _buildStepsPreviewCard(),
          const SizedBox(height: 14),
          if (_statusMessage != null) _buildStatusBanner(),
          if (_statusMessage != null) const SizedBox(height: 14),
          _buildActionButtons(),
          const SizedBox(height: 10),
          _buildTechnicalInspectorButton(),
          if (_showRawJson) ...[
            const SizedBox(height: 12),
            _buildRawJsonViewer(),
          ],
        ],
      ),
    );
  }

  Widget _buildWorkoutOverviewCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.cyanAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.watch_rounded,
                  color: AppTheme.cyanAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.workout.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.workout.sportType.displayName} • ${_formatDate(widget.workout.scheduledDate)}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              CyraBadge(
                label: 'FIT v2 Ready',
                accent: AppTheme.cyanAccent,
                variant: CyraBadgeVariant.solid,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _buildStatChip(
                icon: Icons.straighten_rounded,
                label: UnitPreferencesService.instance.formatDistance(
                  widget.workout.totalDistanceKm,
                  decimals: 1,
                ),
                sublabel: 'Distance'.tr(context),
              ),
              const SizedBox(width: 10),
              _buildStatChip(
                icon: Icons.timer_outlined,
                label: '${widget.workout.totalEstimatedDuration.inMinutes} min',
                sublabel: 'Estimated time'.tr(context),
              ),
              const SizedBox(width: 10),
              _buildStatChip(
                icon: Icons.format_list_numbered_rounded,
                label: '{count} phases'
                    .tr(context)
                    .replaceAll('{count}', '${widget.workout.steps.length}'),
                sublabel: 'Workout steps'.tr(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip({
    required IconData icon,
    required String label,
    required String sublabel,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: Colors.white70),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              sublabel,
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceSelector() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF242426),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.all(4),
      child: Semantics(
        role: SemanticsRole.tabBar,
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: [
            _buildDeviceTab(
              type: WearableDeviceType.garminConnect,
              label: 'Garmin',
              icon: Icons.navigation_rounded,
            ),
            _buildDeviceTab(
              type: WearableDeviceType.appleWatch,
              label: 'Apple Watch',
              icon: Icons.apple_rounded,
            ),
            _buildDeviceTab(
              type: WearableDeviceType.corosApp,
              label: 'COROS / Other'.tr(context),
              icon: Icons.sports_score_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceTab({
    required WearableDeviceType type,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedDevice == type;
    return Expanded(
      child: CyraFocusableTap(
        semanticRole: SemanticsRole.tab,
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        onTap: () {
          HapticService.selection();
          setState(() {
            _selectedDevice = type;
            _statusMessage = null;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.cyanAccent.withValues(alpha: 0.20)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: isSelected
                ? Border.all(
                    color: AppTheme.cyanAccent.withValues(alpha: 0.50),
                    width: 1,
                  )
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? AppTheme.cyanAccent : Colors.white60,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white60,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepsPreviewCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF242426),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PHASES FOR WATCH DISPLAY'.tr(context),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                'Target zones & alerts'.tr(context),
                style: TextStyle(
                  color: AppTheme.cyanAccent.withValues(alpha: 0.9),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: (widget.workout.steps.length * 56.0).clamp(56.0, 220.0),
            child: ListView.separated(
              itemCount: widget.workout.steps.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                thickness: 0.6,
                color: Colors.white.withValues(alpha: 0.05),
              ),
              itemBuilder: (context, index) {
                final step = widget.workout.steps[index];
                return _buildStepRow(step, index + 1);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepRow(StructuredWorkoutStep step, int order) {
    final color = _stepColor(step.stepType);
    final icon = _stepIcon(step.stepType);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
            ),
            child: Icon(icon, size: 12, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      step.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (step.repeatCount > 1) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${step.repeatCount}×',
                          style: const TextStyle(
                            color: Colors.amber,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _formatDurationOrDistance(step),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Text(
              step.targetDescription,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner() {
    final isSuccess = _isSuccess;
    final color = isSuccess ? const Color(0xFF30D158) : const Color(0xFFFF9F0A);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(
              isSuccess
                  ? Icons.check_circle_rounded
                  : Icons.info_outline_rounded,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _statusMessage ?? '',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    if (_isExporting) {
      return Container(
        height: 52,
        decoration: BoxDecoration(
          color: const Color(0xFF242426),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: Semantics(
              liveRegion: true,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                semanticsLabel: 'Loading'.tr(),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.cyanAccent,
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (_selectedDevice == WearableDeviceType.garminConnect) {
      return Column(
        children: [
          // Primary Cloud Sync to Garmin Connect
          CyraButton(
            label:
                (_garminAuth.isConnected
                        ? 'Send directly to Garmin Connect'
                        : 'Send & Connect Garmin Connect')
                    .tr(context),
            icon: Icons.cloud_upload_rounded,
            onPressed: _handleDirectGarminSync,
            expand: true,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // Share .FIT file directly to Garmin Connect App
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _handleShareFitFile,
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: Text(
                    'Share .FIT'.tr(context),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: AppTheme.controlBorder),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ).withFocusRingSide(),
                ),
              ),
              const SizedBox(width: 10),
              // Download / Save .FIT file for USB / Garmin folder
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _handleSaveFitFile,
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: Text(
                    'Save .FIT'.tr(context),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  style:
                      OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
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
      );
    } else if (_selectedDevice == WearableDeviceType.appleWatch) {
      return Column(
        children: [
          CyraButton(
            label: 'Send to Apple Watch (WorkoutKit)'.tr(context),
            icon: Icons.apple_rounded,
            onPressed: _handleAppleWatchExport,
            expand: true,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _handleShareFitFile,
            icon: const Icon(Icons.share_rounded, size: 16),
            label: Text('Share universal .FIT file'.tr(context)),
            style:
                OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ).copyWith(
                  side: AppTheme.focusableBorderSide(AppTheme.controlBorder),
                ),
          ),
        ],
      );
    } else {
      // COROS / Polar / Suunto
      return Row(
        children: [
          Expanded(
            child: CyraButton(
              label: 'Share .FIT file'.tr(context),
              icon: Icons.share_rounded,
              onPressed: _handleShareFitFile,
              expand: true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _handleShareTcxFile,
              icon: const Icon(Icons.file_copy_rounded, size: 16),
              label: Text(
                'Export TCX'.tr(context),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              style:
                  OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ).copyWith(
                    side: AppTheme.focusableBorderSide(AppTheme.controlBorder),
                  ),
            ),
          ),
        ],
      );
    }
  }

  Widget _buildTechnicalInspectorButton() {
    return Center(
      child: Semantics(
        expanded: _showRawJson,
        child: TextButton.icon(
          onPressed: () {
            setState(() {
              _showRawJson = !_showRawJson;
            });
          },
          icon: Icon(
            _showRawJson ? Icons.expand_less_rounded : Icons.code_rounded,
            size: 16,
            color: Colors.white54,
          ),
          label: Text(
            (_showRawJson
                    ? 'Hide technical spec'
                    : 'Show Garmin Connect JSON & FIT spec')
                .tr(context),
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ),
      ),
    );
  }

  Widget _buildRawJsonViewer() {
    final jsonStr = const JsonEncoder.withIndent(
      '  ',
    ).convert(widget.workout.toGarminConnectPayload());

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'GARMIN WORKOUT DTO SCHEMA',
                style: TextStyle(
                  color: AppTheme.cyanAccent,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                ),
              ),
              CyraFocusableTap(
                useMaterialInk: true,
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: jsonStr));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Garmin JSON copied to clipboard!'.tr(context),
                      ),
                      duration: const Duration(seconds: 5),
                      showCloseIcon: true,
                    ),
                  );
                },
                child: Row(
                  children: [
                    const Icon(
                      Icons.copy_rounded,
                      size: 12,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Copy'.tr(context),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 180),
            child: SingleChildScrollView(
              child: SelectableText(
                jsonStr,
                style: const TextStyle(
                  color: Color(0xFFD4D4D8),
                  fontSize: 10,
                  fontFamily: 'monospace',
                  height: 1.35,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Actions ---

  Future<void> _handleDirectGarminSync() async {
    HapticService.selection();
    setState(() {
      _isExporting = true;
      _statusMessage = null;
    });

    try {
      final success = await _syncService.pushWorkoutToDevice(
        workout: widget.workout,
        deviceType: WearableDeviceType.garminConnect,
      );

      if (mounted) {
        setState(() {
          _isExporting = false;
          _isSuccess = success;
          if (success) {
            _statusMessage =
                '✅ Workout synced to Garmin Connect! Open your Garmin watch and select "{title}" under Training > Training Calendar.'
                    .tr()
                    .replaceAll('{title}', widget.workout.title);
          } else {
            _statusMessage =
                '⚠️ Cloud sync requires signing in to Garmin Connect. Use "Share .FIT" to send directly to the Garmin app.'
                    .tr();
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _isSuccess = false;
          _statusMessage = 'Sync error: {error}'.tr().replaceAll(
            '{error}',
            '$e',
          );
        });
      }
    }
  }

  Future<void> _handleShareFitFile() async {
    HapticService.selection();
    setState(() {
      _isExporting = true;
    });

    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null
          ? (box.localToGlobal(Offset.zero) & box.size)
          : null;

      await _syncService.shareFitFile(
        widget.workout,
        sharePositionOrigin: origin,
      );

      if (mounted) {
        setState(() {
          _isExporting = false;
          _isSuccess = true;
          _statusMessage =
              '🚀 Choose "Garmin Connect" in the system share sheet. The workout will upload straight to your watch.'
                  .tr();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _isSuccess = false;
          _statusMessage = 'Error sharing .FIT file: {error}'.tr().replaceAll(
            '{error}',
            '$e',
          );
        });
      }
    }
  }

  Future<void> _handleSaveFitFile() async {
    HapticService.selection();
    setState(() {
      _isExporting = true;
    });

    try {
      final file = await _syncService.exportFitFile(widget.workout);
      if (mounted) {
        setState(() {
          _isExporting = false;
          _isSuccess = true;
          _statusMessage =
              '💾 File saved: {file}\nCopy it over USB to "GARMIN/WORKOUTS" or "GARMIN/NEWFILES" on your watch.'
                  .tr()
                  .replaceAll('{file}', file.path.split('/').last);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _isSuccess = false;
          _statusMessage = 'Save error: {error}'.tr().replaceAll(
            '{error}',
            '$e',
          );
        });
      }
    }
  }

  Future<void> _handleShareTcxFile() async {
    HapticService.selection();
    setState(() {
      _isExporting = true;
    });

    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null
          ? (box.localToGlobal(Offset.zero) & box.size)
          : null;

      await _syncService.shareTcxFile(
        widget.workout,
        sharePositionOrigin: origin,
      );

      if (mounted) {
        setState(() {
          _isExporting = false;
          _isSuccess = true;
          _statusMessage = 'TCX workout ready to share.'.tr();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _isSuccess = false;
          _statusMessage = 'TCX export error: {error}'.tr().replaceAll(
            '{error}',
            '$e',
          );
        });
      }
    }
  }

  Future<void> _handleAppleWatchExport() async {
    HapticService.selection();
    setState(() {
      _isExporting = true;
      _statusMessage = null;
    });

    var success = false;
    try {
      success = await _syncService.pushWorkoutToDevice(
        workout: widget.workout,
        deviceType: WearableDeviceType.appleWatch,
      );
    } catch (_) {
      success = false;
    }

    if (mounted) {
      setState(() {
        _isExporting = false;
        _isSuccess = success;
        _statusMessage =
            (success
                    ? '🍏 Structured workout sent to Apple Watch via Apple WorkoutKit.'
                    : '⚠️ Direct Apple WorkoutKit export is unavailable on this device. Please use .FIT or .TCX export above.')
                .tr();
      });
    }
  }

  // --- Formatters & Helpers ---

  String _formatDate(DateTime d) {
    return '${d.day}.${d.month}.${d.year}';
  }

  String _formatDurationOrDistance(StructuredWorkoutStep step) {
    if (step.distanceMeters != null && step.distanceMeters! > 0) {
      if (UnitPreferencesService.instance.isImperial ||
          step.distanceMeters! >= 1000) {
        return UnitPreferencesService.instance.formatDistance(
          step.distanceMeters! / 1000.0,
          decimals: 2,
        );
      }
      return UnitPreferencesService.instance.formatShortDistanceMeters(
        step.distanceMeters!,
      );
    } else if (step.durationSeconds != null && step.durationSeconds! > 0) {
      final mins = step.durationSeconds! ~/ 60;
      final secs = step.durationSeconds! % 60;
      if (secs == 0) return '$mins min';
      return '$mins min $secs s';
    }
    return 'Lap Button Press'.tr(context);
  }

  Color _stepColor(WorkoutStepType type) {
    switch (type) {
      case WorkoutStepType.warmup:
        return const Color(0xFFFF9F0A);
      case WorkoutStepType.interval:
      case WorkoutStepType.repeat:
        return const Color(0xFFFF453A);
      case WorkoutStepType.recovery:
        return const Color(0xFF64D2FF);
      case WorkoutStepType.rest:
        return const Color(0xFFBF5AF2);
      case WorkoutStepType.cooldown:
        return const Color(0xFF30D158);
    }
  }

  IconData _stepIcon(WorkoutStepType type) {
    switch (type) {
      case WorkoutStepType.warmup:
        return Icons.wb_sunny_outlined;
      case WorkoutStepType.interval:
      case WorkoutStepType.repeat:
        return Icons.bolt_rounded;
      case WorkoutStepType.recovery:
        return Icons.refresh_rounded;
      case WorkoutStepType.rest:
        return Icons.pause_circle_outline_rounded;
      case WorkoutStepType.cooldown:
        return Icons.ac_unit_rounded;
    }
  }
}
