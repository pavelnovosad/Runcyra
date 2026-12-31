import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../models/today_brief_models.dart';
import '../services/haptic_service.dart';
import '../widgets/cyra/cyra.dart';

class RaceCompanionScreen extends StatelessWidget {
  const RaceCompanionScreen({
    super.key,
    required this.companion,
    required this.onPrimaryAction,
  });

  final TodayRaceCompanion companion;
  final VoidCallback onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Race Companion',
      bottomNavigationBar: _buildBottomBar(context),
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Live Race Companion'.tr(),
            eyebrow: 'PRE-RACE RUNWAY',
            actions: [
              CyraBadge(
                label: companion.countdownLabel,
                variant: CyraBadgeVariant.glow,
                accent: const Color(0xFFF59E0B),
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate.fixed([
                _buildHero(),
                const SizedBox(height: 18),
                _buildCueBoard(),
                const SizedBox(height: 18),
                _buildChecklist(),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return ClipRRect(
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF070B18).withValues(alpha: 0.85),
          border: Border(
            top: BorderSide(
              color: Colors.white.withValues(alpha: 0.08),
              width: 0.5,
            ),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          12 + MediaQuery.paddingOf(context).bottom,
        ),
        child: CyraButton(
          label: companion.primaryLabel,
          icon: Icons.flag_rounded,
          expand: true,
          accent: const Color(0xFF38BDF8),
          onPressed: () {
            HapticService.success();
            onPrimaryAction();
          },
        ),
      ),
    );
  }

  Widget _buildHero() {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 28,
      elevation: CyraElevation.e2,
      glow: const Color(0xFF38BDF8).withValues(alpha: 0.15),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              companion.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            companion.summary,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.74),
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _metric(
                  title: 'Countdown'.tr(),
                  value: companion.countdownLabel,
                  detail: 'Race pressure window'.tr(),
                  accent: const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _metric(
                  title: 'Mental cue'.tr(),
                  value: '1 cue',
                  detail: 'Keep the execution simple'.tr(),
                  accent: const Color(0xFF8B5CF6),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCueBoard() {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 26,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SemanticHeading(
            level: 2,
            child: Text(
              'Execution runway'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'The companion should keep the last days before the race tight: fewer tabs, clearer cues, and one calmer path into execution.'
                .tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 13,
              height: 1.42,
            ),
          ),
          const SizedBox(height: 16),
          _cueLine(
            icon: Icons.cloud_outlined,
            accent: const Color(0xFF38BDF8),
            label: 'Conditions'.tr(),
            text: companion.conditionsLine,
          ),
          const SizedBox(height: 12),
          _cueLine(
            icon: Icons.speed_rounded,
            accent: const Color(0xFFF97316),
            label: 'Pacing'.tr(),
            text: companion.pacingLine,
          ),
          const SizedBox(height: 12),
          _cueLine(
            icon: Icons.restaurant_rounded,
            accent: const Color(0xFF22C55E),
            label: 'Fuel'.tr(),
            text: companion.fuelLine,
          ),
          const SizedBox(height: 12),
          _cueLine(
            icon: Icons.checkroom_rounded,
            accent: const Color(0xFF06B6D4),
            label: 'Gear'.tr(),
            text: companion.gearLine,
          ),
          const SizedBox(height: 12),
          _cueLine(
            icon: Icons.psychology_alt_rounded,
            accent: const Color(0xFFEC4899),
            label: 'Mental cue'.tr(),
            text: companion.mentalCue,
          ),
        ],
      ),
    );
  }

  Widget _buildChecklist() {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 26,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SemanticHeading(
            level: 2,
            child: Text(
              'Checklist'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Use this as a runway, not a second brain. The goal is to reduce friction before the race, not create more browsing.'
                .tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 13,
              height: 1.42,
            ),
          ),
          const SizedBox(height: 16),
          ...companion.checklist.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CyraCard(
                tone: CyraCardTone.dark,
                radius: 18,
                elevation: CyraElevation.e0,
                padding: const EdgeInsets.all(14),
                onTap: () => HapticService.selection(),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF38BDF8),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 14,
                          height: 1.4,
                        ),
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

  Widget _metric({
    required String title,
    required String value,
    required String detail,
    required Color accent,
  }) {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 18,
      elevation: CyraElevation.e0,
      glow: accent.withValues(alpha: 0.08),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              fontFeatures: <ui.FontFeature>[ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.62),
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cueLine({
    required IconData icon,
    required Color accent,
    required String label,
    required String text,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                text,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
