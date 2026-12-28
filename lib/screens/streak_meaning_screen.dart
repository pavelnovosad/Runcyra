import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../models/streak_meaning_models.dart';
import '../widgets/app_cinematic_background.dart';
import '../widgets/cyra/cyra.dart';

class StreakMeaningScreen extends StatelessWidget {
  const StreakMeaningScreen({
    super.key,
    required this.snapshot,
    required this.onOpenTraining,
    required this.onOpenNutrition,
    required this.onOpenRecovery,
  });

  final MeaningfulStreakSnapshot snapshot;
  final VoidCallback onOpenTraining;
  final VoidCallback onOpenNutrition;
  final VoidCallback onOpenRecovery;

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Streak Insights',
      variant: AppBackgroundVariant.onboarding,
      hueShift: 0.67,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Streaks with meaning'.tr(),
            eyebrow: snapshot.primaryLabel.toUpperCase(),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: CyraBadge(
                    label: '${snapshot.lanes.length} lanes',
                    accent: const Color(0xFF818CF8),
                    compact: true,
                  ),
                ),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: _Hero(snapshot: snapshot),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: snapshot.lanes.length,
              itemBuilder: (context, index) {
                final lane = snapshot.lanes[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _LaneCard(lane: lane, onTap: () => _openLane(lane)),
                );
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  void _openLane(MeaningfulStreakLane lane) {
    switch (lane.type) {
      case MeaningfulStreakType.discipline:
        onOpenTraining();
        break;
      case MeaningfulStreakType.protein:
        onOpenNutrition();
        break;
      case MeaningfulStreakType.recovery:
        onOpenRecovery();
        break;
    }
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.snapshot});

  final MeaningfulStreakSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      radius: 28,
      elevation: CyraElevation.e2,
      padding: const EdgeInsets.all(22),
      glow: const Color(0xFF6366F1).withValues(alpha: 0.15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CyraBadge(
            label: snapshot.primaryLabel.tr(),
            accent: const Color(0xFF818CF8),
            compact: true,
            variant: CyraBadgeVariant.subtle,
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              snapshot.headline.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
                height: 1.15,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            snapshot.summary.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Text(
              snapshot.returnHook.tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.74),
                height: 1.45,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LaneCard extends StatelessWidget {
  const _LaneCard({required this.lane, required this.onTap});

  final MeaningfulStreakLane lane;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = _accentForType(lane.type);
    return CyraCard(
      radius: 24,
      elevation: lane.isPrimary ? CyraElevation.e2 : CyraElevation.e1,
      glow: lane.isPrimary ? accent : null,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: SemanticHeading(
                  level: 2,
                  child: Text(
                    lane.title.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              CyraBadge(
                label: lane.statusLabel.tr(),
                accent: accent,
                compact: true,
                variant: lane.isPrimary
                    ? CyraBadgeVariant.solid
                    : CyraBadgeVariant.subtle,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            lane.headline.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          CyraProgressBar(
            progress: lane.progress.clamp(0.0, 1.0),
            accent: accent,
            height: 8,
          ),
          const SizedBox(height: 10),
          Text(
            lane.summary.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.70),
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Text(
                '${lane.dayCount}',
                style: TextStyle(
                  color: accent,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const <ui.FontFeature>[
                    ui.FontFeature.tabularFigures(),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  lane.nextAction.tr(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.76),
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          CyraButton(
            label: _ctaLabel(lane.type).tr(),
            icon: Icons.arrow_forward_rounded,
            variant: CyraButtonVariant.secondary,
            accent: accent,
            compact: true,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }

  static String _ctaLabel(MeaningfulStreakType type) {
    switch (type) {
      case MeaningfulStreakType.discipline:
        return 'Open training';
      case MeaningfulStreakType.protein:
        return 'Open nutrition';
      case MeaningfulStreakType.recovery:
        return 'Open recovery';
    }
  }

  static Color _accentForType(MeaningfulStreakType type) {
    switch (type) {
      case MeaningfulStreakType.discipline:
        return const Color(0xFF38BDF8);
      case MeaningfulStreakType.protein:
        return const Color(0xFF22C55E);
      case MeaningfulStreakType.recovery:
        return const Color(0xFFF97316);
    }
  }
}
