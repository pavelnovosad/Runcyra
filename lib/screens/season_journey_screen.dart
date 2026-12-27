import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../models/today_brief_models.dart';
import '../services/haptic_service.dart';
import '../widgets/app_cinematic_background.dart';
import '../widgets/cyra/cyra.dart';
import '../localization/app_strings.dart';

class SeasonJourneyScreen extends StatelessWidget {
  const SeasonJourneyScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.moments,
  });

  final String title;
  final String subtitle;
  final List<SeasonJourneyMoment> moments;

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Season Journey',
      variant: AppBackgroundVariant.stats,
      hueShift: 0.57,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Season Journey'.tr(),
            eyebrow: '{n} marker|{n} markers|{n} markers'.trPlural(
              moments.length,
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: _buildHero(),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CyraSectionHeader(
                    title: 'Timeline'.tr(),
                    accent: const Color(0xFF38BDF8),
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'The goal is not more cards. The goal is one readable season arc: target, load, recovery windows and the next pressure point.'
                        .tr(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverList.builder(
              itemCount: moments.length,
              itemBuilder: (context, index) {
                final moment = moments[index];
                final isLast = index == moments.length - 1;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _timelineCard(moment: moment, isLast: isLast),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero() {
    return CyraCard(
      radius: 28,
      elevation: CyraElevation.e2,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.74),
              fontSize: 14,
              height: 1.42,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _metric(
                title: 'Journey markers'.tr(),
                value: '${moments.length}',
                detail: 'Season checkpoints in view'.tr(),
                accent: const Color(0xFF38BDF8),
              ),
              _metric(
                title: 'Story mode'.tr(),
                value: 'Live'.tr(),
                detail: 'Progress reads like one arc'.tr(),
                accent: const Color(0xFFF59E0B),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _timelineCard({
    required SeasonJourneyMoment moment,
    required bool isLast,
  }) {
    return CyraCard(
      radius: 24,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(18),
      onTap: () => HapticService.selection(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Column(
            children: <Widget>[
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: moment.accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: moment.accent.withValues(alpha: 0.5),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 96,
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    color: moment.accent.withValues(alpha: 0.30),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  moment.label.toUpperCase(),
                  style: TextStyle(
                    color: moment.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  moment.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  moment.detail,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.74),
                    fontSize: 13,
                    height: 1.42,
                  ),
                ),
              ],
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
      radius: 18,
      elevation: CyraElevation.e0,
      padding: const EdgeInsets.all(14),
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              value,
              style: TextStyle(
                color: accent,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.62),
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
