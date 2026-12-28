import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../services/haptic_service.dart';
import '../widgets/app_cinematic_background.dart';
import '../widgets/cyra/cyra.dart';

class PostSessionStoryScreen extends StatelessWidget {
  const PostSessionStoryScreen({
    super.key,
    required this.label,
    required this.headline,
    required this.meaningBody,
    required this.tomorrowHeadline,
    required this.tomorrowBody,
    required this.carryoverLabel,
    required this.recoveryLabel,
    required this.keySignals,
    this.metadataLine,
    this.raceSignal,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final String label;
  final String headline;
  final String meaningBody;
  final String tomorrowHeadline;
  final String tomorrowBody;
  final String carryoverLabel;
  final String recoveryLabel;
  final List<String> keySignals;
  final String? metadataLine;
  final String? raceSignal;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final chips = <String>[
      carryoverLabel,
      recoveryLabel,
      if (raceSignal != null && raceSignal!.trim().isNotEmpty) raceSignal!,
    ];

    return CyraScaffold(
      routeTitle: 'Post Session Story',
      variant: AppBackgroundVariant.social,
      hueShift: 0.17,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Post-session readout'.tr(),
            eyebrow: label.toUpperCase(),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: _StoryHero(
                label: label,
                headline: headline,
                meaningBody: meaningBody,
                metadataLine: metadataLine,
              ),
            ),
          ),
          if (chips.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: chips
                      .map(
                        (chip) => CyraBadge(
                          label: chip,
                          accent: const Color(0xFF38BDF8),
                          variant: CyraBadgeVariant.glow,
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _MeaningCard(
                title: 'Tomorrow protection'.tr(),
                headline: tomorrowHeadline,
                body: tomorrowBody,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _SignalBoard(signals: keySignals),
            ),
          ),
          if ((primaryActionLabel != null && onPrimaryAction != null) ||
              (secondaryActionLabel != null && onSecondaryAction != null))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                child: _ActionBoard(
                  primaryActionLabel: primaryActionLabel,
                  onPrimaryAction: onPrimaryAction,
                  secondaryActionLabel: secondaryActionLabel,
                  onSecondaryAction: onSecondaryAction,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StoryHero extends StatelessWidget {
  const _StoryHero({
    required this.label,
    required this.headline,
    required this.meaningBody,
    this.metadataLine,
  });

  final String label;
  final String headline;
  final String meaningBody;
  final String? metadataLine;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      radius: 28,
      elevation: CyraElevation.e2,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.history_edu_rounded,
                  color: Color(0xFF93C5FD),
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label.tr(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Semantics(
                      header: true,
                      headingLevel: 1,
                      child: Text(
                        'What the effort means'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (metadataLine != null && metadataLine!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              metadataLine!.tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.64),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const <ui.FontFeature>[
                  ui.FontFeature.tabularFigures(),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            headline.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            meaningBody.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _MeaningCard extends StatelessWidget {
  const _MeaningCard({
    required this.title,
    required this.headline,
    required this.body,
  });

  final String title;
  final String headline;
  final String body;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      radius: 24,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SemanticHeading(
            level: 2,
            child: Text(
              title.tr(),
              style: const TextStyle(
                color: Color(0xFFF59E0B),
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            headline.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.74),
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SignalBoard extends StatelessWidget {
  const _SignalBoard({required this.signals});

  final List<String> signals;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      radius: 24,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Signals to carry forward'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 14),
          ...signals.map(
            (signal) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF22C55E).withValues(alpha: 0.5),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      signal.tr(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.74),
                        fontSize: 13,
                        height: 1.45,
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
}

class _ActionBoard extends StatelessWidget {
  const _ActionBoard({
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Next move'.tr(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            if (primaryActionLabel != null && onPrimaryAction != null)
              CyraButton(
                variant: CyraButtonVariant.primary,
                accent: const Color(0xFF38BDF8),
                onPressed: () {
                  HapticService.success();
                  onPrimaryAction!();
                },
                icon: Icons.arrow_forward_rounded,
                label: primaryActionLabel!.tr(),
              ),
            if (secondaryActionLabel != null && onSecondaryAction != null)
              CyraButton(
                variant: CyraButtonVariant.secondary,
                accent: const Color(0xFF38BDF8),
                onPressed: () {
                  HapticService.selection();
                  onSecondaryAction!();
                },
                icon: Icons.open_in_new_rounded,
                label: secondaryActionLabel!.tr(),
              ),
          ],
        ),
      ],
    );
  }
}
