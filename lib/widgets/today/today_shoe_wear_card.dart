import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../models/equipment_intelligence_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../services/equipment_intelligence_service.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../cyra/cyra.dart';
import '../whoop/shoe_cushioning_whoop_ring.dart';
import '../../localization/app_strings.dart';

/// Clean, high-density Apple Bento card tracking active running shoes and foam cushioning decay.
///
/// Adheres strictly to the Figma UI3 / Apple HIG standard:
/// - Calm, non-intrusive aesthetic (#141416 surface, 0.8px border)
/// - Tabular numerals (`FontFeature.tabularFigures()`) to prevent layout shift
/// - Clear sports-science wear status (fresh -> fatigue -> replacement threshold)
/// - Tap to view full shoe rotation drawer
class TodayShoeWearCard extends StatefulWidget {
  final UserProfile? profile;
  final List<TrainingSession> allSessions;
  final VoidCallback? onOpenEquipment;

  const TodayShoeWearCard({
    super.key,
    required this.profile,
    required this.allSessions,
    this.onOpenEquipment,
  });

  @override
  State<TodayShoeWearCard> createState() => _TodayShoeWearCardState();
}

class _TodayShoeWearCardState extends State<TodayShoeWearCard> {
  static const Color _textSecondary = Color(0xFF52525B);
  static const Color _greenFresh = Color(0xFF15803D);
  static const Color _amberFatigue = Color(0xFFB45309);
  static const Color _redCritical = Color(0xFFB91C1C);

  List<EquipmentItem> _runningShoes = const [];
  EquipmentIntelligenceSnapshot? _cachedSnapshot;

  VoidCallback? get onOpenEquipment => widget.onOpenEquipment;

  @override
  void initState() {
    super.initState();
    _recomputeShoeSnapshot();
  }

  @override
  void didUpdateWidget(covariant TodayShoeWearCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.profile, widget.profile) ||
        !identical(oldWidget.allSessions, widget.allSessions) ||
        oldWidget.allSessions.length != widget.allSessions.length) {
      _recomputeShoeSnapshot();
    }
  }

  void _recomputeShoeSnapshot() {
    final equipmentList = widget.profile?.equipment ?? <EquipmentItem>[];
    final runningShoes = equipmentList
        .where(
          (e) =>
              !e.isRetired &&
              (e.category == EquipmentCategory.runningShoes ||
                  e.category == EquipmentCategory.spikes),
        )
        .toList();

    if (runningShoes.isEmpty) {
      _runningShoes = const [];
      _cachedSnapshot = null;
      return;
    }

    runningShoes.sort((a, b) {
      final aIsDefault =
          a.isDefault && a.defaultFor == EquipmentDefaultFor.running;
      final bIsDefault =
          b.isDefault && b.defaultFor == EquipmentDefaultFor.running;
      if (aIsDefault && !bIsDefault) return -1;
      if (!aIsDefault && bIsDefault) return 1;
      return b.totalDistance.compareTo(a.totalDistance);
    });

    _runningShoes = runningShoes;
    _cachedSnapshot = const EquipmentIntelligenceService().build(
      equipment: runningShoes,
      sessions: widget.allSessions,
      profile: widget.profile,
    );
  }

  @override
  Widget build(BuildContext context) {
    final runningShoes = _runningShoes;
    final snapshot = _cachedSnapshot;

    if (runningShoes.isEmpty || snapshot == null) {
      return _buildEmptyState(context);
    }

    final primaryShoe = runningShoes.first;
    final summary = snapshot.usageByEquipmentId[primaryShoe.id];

    final displayDistanceKm =
        summary?.displayDistanceKm ?? primaryShoe.totalDistance;
    final isCarbon =
        primaryShoe.isCarbonPlated ?? (summary?.isCarbonPlated ?? false);
    final thresholdKm = primaryShoe.maxDistanceKm ?? (isCarbon ? 350.0 : 700.0);
    final cushioningIntegrity =
        summary?.cushioningIntegrity ??
        (1.0 - (displayDistanceKm / thresholdKm)).clamp(0.0, 1.0);
    final wearRatio = (displayDistanceKm / thresholdKm).clamp(0.0, 1.0);
    final remainingKm = math.max(0.0, thresholdKm - displayDistanceKm);

    final Color statusColor;
    final String statusLabel;
    if (displayDistanceKm > thresholdKm || cushioningIntegrity < 0.40) {
      statusColor = _redCritical;
      statusLabel = 'Replacement recommended'.tr(context);
    } else if (wearRatio >= 0.65 || cushioningIntegrity < 0.65) {
      statusColor = _amberFatigue;
      statusLabel = 'Foam wear'.tr(context);
    } else {
      statusColor = _greenFresh;
      statusLabel = 'Excellent condition'.tr(context);
    }

    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      onTap: () {
        HapticService.light();
        _showShoeRotationModal(context, runningShoes, snapshot);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: Micro-label and Rotation Chip
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const IconlySquircleBadge(
                    glyph: IconlyGlyph.shoe,
                    style: IconlyStyle.bulk,
                    color: Color(0xFFC2410C),
                    size: 28,
                    iconSize: 15,
                    radius: 9,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'SHOE ROTATION & CUSHIONING'.tr(context),
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (runningShoes.length > 1) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.08),
                          width: 0.5,
                        ),
                      ),
                      child: Text(
                        '{count} in rotation'
                            .tr(context)
                            .replaceAll('{count}', '${runningShoes.length}'),
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF636366),
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Main content: Shoe details on the left, Whoop ring on the right
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primaryShoe.name,
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatShoeRole(context, primaryShoe),
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Wear Progress Bar
                    Semantics(
                      label: 'Shoe wear',
                      value: '${(wearRatio.clamp(0.0, 1.0) * 100).round()}%',
                      child: Container(
                        height: 7,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E5EA),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: const Color(0xFF76767A),
                            width: 1.0,
                          ),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: wearRatio,
                            child: Container(
                              height: 5,
                              decoration: BoxDecoration(
                                color: statusColor,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),

                    // Tabular Distance & Remaining Life
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${UnitPreferencesService.instance.distanceInPreferredUnit(displayDistanceKm).toStringAsFixed(0)} / ${UnitPreferencesService.instance.formatDistance(thresholdKm, decimals: 0)}',
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                        Flexible(
                          child: Text(
                            remainingKm > 0
                                ? '$statusLabel · ${'{dist} left'.tr(context).replaceAll('{dist}', UnitPreferencesService.instance.formatDistance(remainingKm, decimals: 0))}'
                                : statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),

              // Foam Health Whoop Ring
              ShoeCushioningWhoopRing(
                cushioningIntegrity: cushioningIntegrity,
                effectiveDistanceKm:
                    summary?.effectiveDistanceKm ?? displayDistanceKm,
                size: 64,
                shoeName: primaryShoe.name,
                showBadge: false,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          const IconlySquircleBadge(
            glyph: IconlyGlyph.shoe,
            style: IconlyStyle.bulk,
            color: Color(0xFFC2410C),
            size: 36,
            iconSize: 18,
            radius: 10,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Shoe wear tracking'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Add running shoes to monitor foam degradation'.tr(context),
                  style: const TextStyle(color: _textSecondary, fontSize: 11.5),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              HapticService.light();
              onOpenEquipment?.call();
            },
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFC2410C),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Text('Add'.tr(context)),
          ),
        ],
      ),
    );
  }

  String _formatShoeRole(BuildContext context, EquipmentItem shoe) {
    if (shoe.isCarbonPlated == true) {
      return 'Carbon racing shoe'.tr(context);
    }
    switch (shoe.shoeRole) {
      case 'race':
        return 'Racing shoe'.tr(context);
      case 'tempo':
        return 'Tempo training'.tr(context);
      case 'recovery':
        return 'Recovery jog'.tr(context);
      case 'trail':
        return 'Trail shoe'.tr(context);
      case 'track':
        return 'Track spikes'.tr(context);
      case 'daily':
      default:
        return 'Daily trainer'.tr(context);
    }
  }

  void _showShoeRotationModal(
    BuildContext context,
    List<EquipmentItem> shoes,
    EquipmentIntelligenceSnapshot snapshot,
  ) {
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Shoe rotation'.tr(context),
      backgroundColor: const Color(0xFF141416),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Running shoe rotation'.tr(ctx),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        onOpenEquipment?.call();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFF5E3A),
                        padding: EdgeInsets.zero,
                      ),
                      child: Text('Manage'.tr(ctx)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SizedBox(
                    height: (shoes.length * 86.0).clamp(
                      0.0,
                      MediaQuery.sizeOf(ctx).height * 0.5,
                    ),
                    child: ListView.separated(
                      itemCount: shoes.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final shoe = shoes[index];
                        final summary = snapshot.usageByEquipmentId[shoe.id];
                        final dist =
                            summary?.displayDistanceKm ?? shoe.totalDistance;
                        final isCarbon =
                            shoe.isCarbonPlated ??
                            (summary?.isCarbonPlated ?? false);
                        final maxDist =
                            shoe.maxDistanceKm ?? (isCarbon ? 350.0 : 700.0);
                        final integrity =
                            summary?.cushioningIntegrity ??
                            (1.0 - (dist / maxDist)).clamp(0.0, 1.0);
                        final isDefault =
                            shoe.isDefault &&
                            shoe.defaultFor == EquipmentDefaultFor.running;

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1C1C1E),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDefault
                                  ? const Color(
                                      0xFFFF5E3A,
                                    ).withValues(alpha: 0.4)
                                  : Colors.white.withValues(alpha: 0.06),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            children: [
                              ShoeCushioningWhoopRing(
                                cushioningIntegrity: integrity,
                                effectiveDistanceKm:
                                    summary?.effectiveDistanceKm ?? dist,
                                size: 46,
                                showBadge: false,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            shoe.name,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isDefault)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(
                                                0xFFFF5E3A,
                                              ).withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'DEFAULT'.tr(context),
                                              style: const TextStyle(
                                                color: Color(0xFFFF5E3A),
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.4,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${UnitPreferencesService.instance.distanceInPreferredUnit(dist).toStringAsFixed(0)} / ${UnitPreferencesService.instance.formatDistance(maxDist, decimals: 0)} • ${_formatShoeRole(context, shoe)}',
                                      style: const TextStyle(
                                        color: Color(0xFF98989F),
                                        fontSize: 11.5,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
