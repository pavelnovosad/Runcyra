import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/live/live_runner_state.dart';
import '../../screens/training/live_spectator_screen.dart';
import '../../services/haptic_service.dart';
import '../../services/live/live_spectator_service.dart';
import '../social/athlete_qr_sheet.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../theme/app_motion.dart';
import '../cyra/cyra_route_title.dart';
import '../../theme/app_theme.dart';

/// Top horizontal bar displayed in the Training tab showing active runners.
///
/// Features:
/// - Dynamic badge `🔴 Live Trénink (X)` with a pulsing red beacon.
/// - Gracefully collapses when no friends are currently running (X = 0).
/// - Horizontal card scroller of runners on track (avatar, pace, and plan phase).
/// - Tapping a card navigates directly to [LiveSpectatorScreen].
class LiveTrainingBar extends StatefulWidget {
  const LiveTrainingBar({super.key});

  @override
  State<LiveTrainingBar> createState() => _LiveTrainingBarState();
}

class _LiveTrainingBarState extends State<LiveTrainingBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beaconController;

  @override
  void initState() {
    super.initState();
    _beaconController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    LiveSpectatorService.instance.addListener(_syncTickerState);
    AppMotion.pauseLiveUpdates.addListener(_syncTickerState);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTickerState();
  }

  void _syncTickerState() {
    if (!mounted) return;
    final hasRunners = LiveSpectatorService.instance.activeRunners.isNotEmpty;
    if (hasRunners && !AppMotion.shouldPauseContinuous(context)) {
      if (!_beaconController.isAnimating) {
        _beaconController.repeat(reverse: true);
      }
    } else if (_beaconController.isAnimating) {
      _beaconController.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncTickerState);
    LiveSpectatorService.instance.removeListener(_syncTickerState);
    _beaconController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LiveSpectatorService.instance,
      builder: (context, _) {
        final runners = LiveSpectatorService.instance.activeRunners;
        final count = runners.length;

        return AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOutCubic,
          child: count == 0
              ? const SizedBox.shrink()
              : _buildBarContent(context, runners, count),
        );
      },
    );
  }

  Widget _buildBarContent(
    BuildContext context,
    List<LiveRunnerSummary> runners,
    int count,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: 🔴 Live Trénink (X)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildPulsingRedDot(),
                  const SizedBox(width: 7),
                  Text(
                    'Live Training ({count})'
                        .tr(context)
                        .replaceAll('{count}', '$count'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  if (runners.any((r) => r.isDemo)) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF9F0A).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: const Color(
                            0xFFFF9F0A,
                          ).withValues(alpha: 0.35),
                          width: 0.6,
                        ),
                      ),
                      child: const Text(
                        'DEMO',
                        style: TextStyle(
                          color: Color(0xFFFF9F0A),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CyraFocusableTap(
                    onTap: () {
                      HapticService.selection();
                      AthleteQrSheet.show(
                        context: context,
                        userId: 'current_user',
                        name: 'Ty',
                        club: 'Runcyra Athletics',
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.qr_code_rounded,
                            size: 13,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'QR Code'.tr(context),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Friends on course'.tr(context),
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Horizontal scroller of active runners (stacks vertically at large text scale)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Builder(
              builder: (context) {
                final largeText =
                    MediaQuery.textScalerOf(context).scale(1) > 1.3;
                final cards = [
                  for (var i = 0; i < runners.length; i++)
                    _RunnerCard(
                      runner: runners[i],
                      beaconAnimation: _beaconController,
                      onTap: () {
                        HapticService.selection();
                        Navigator.of(context).push(
                          cyraPageRoute(
                            routeName: '/live_spectator_screen',
                            title: 'Live Spectator',
                            builder: (_) =>
                                LiveSpectatorScreen(runner: runners[i]),
                          ),
                        );
                      },
                    ),
                ];
                if (largeText) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        cards[i],
                      ],
                    ],
                  );
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        cards[i],
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPulsingRedDot() {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _beaconController,
        builder: (context, _) {
          final scale = 0.85 + (_beaconController.value * 0.35);
          final glowOpacity = 0.4 + (_beaconController.value * 0.6);

          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: scale * 1.5,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(
                      0xFFFF3E55,
                    ).withValues(alpha: glowOpacity * 0.35),
                  ),
                ),
              ),
              Container(
                width: 7.5,
                height: 7.5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFF3E55),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(
                        0xFFFF3E55,
                      ).withValues(alpha: glowOpacity),
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RunnerCard extends StatefulWidget {
  final LiveRunnerSummary runner;
  final Animation<double> beaconAnimation;
  final VoidCallback onTap;

  const _RunnerCard({
    required this.runner,
    required this.beaconAnimation,
    required this.onTap,
  });

  @override
  State<_RunnerCard> createState() => _RunnerCardState();
}

class _RunnerCardState extends State<_RunnerCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final runner = widget.runner;

    return CyraFocusableTap(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xF2131826), // Apple dark card (no blur cost)
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: runner.isFastInterval
                  ? const Color(0xFFFF5A36).withValues(alpha: 0.25)
                  : Colors.white.withValues(alpha: 0.08),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Builder(
            builder: (context) {
              final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
              final details = Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        runner.userName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                      if (runner.isFastInterval)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFFF5A36,
                            ).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'INTERVAL',
                            style: TextStyle(
                              color: Color(0xFFFF7A59),
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        runner.paceFormatted,
                        style: TextStyle(
                          color: runner.isFastInterval
                              ? const Color(0xFFFF7A59)
                              : const Color(0xFF38BDF8),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        ' • ',
                        style: TextStyle(
                          color: Colors.white.withValues(
                            alpha: 0.3,
                          ), // wcag-inactive: decorative separator
                          fontSize: 11,
                        ),
                      ),
                      if (largeText)
                        Expanded(
                          child: Text(
                            runner.planPhase,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 160),
                          child: Text(
                            runner.planPhase,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );

              return Row(
                mainAxisSize: largeText ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  // Circular avatar with pulsing border
                  _buildPulsingAvatar(runner),

                  const SizedBox(width: 10),

                  // Runner Details: Name & Pace • Phase
                  largeText ? Expanded(child: details) : details,

                  const SizedBox(width: 8),

                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPulsingAvatar(LiveRunnerSummary runner) {
    final borderColor = runner.isFastInterval
        ? const Color(0xFFFF5A36)
        : const Color(0xFFFF3E55);
    final avatarChild = CircleAvatar(
      backgroundColor: const Color(0xFF242A38),
      child: Text(
        _getInitials(runner.userName),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: widget.beaconAnimation,
        child: avatarChild,
        builder: (context, child) {
          final borderOpacity = 0.4 + (widget.beaconAnimation.value * 0.6);

          return Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: borderColor.withValues(alpha: borderOpacity),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: borderColor.withValues(alpha: borderOpacity * 0.4),
                  blurRadius: 6,
                ),
              ],
            ),
            child: child,
          );
        },
      ),
    );
  }

  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  static String _getInitials(String name) {
    final parts = name.trim().split(_whitespaceRegex);
    if (parts.isEmpty) return 'R';
    if (parts.length == 1) {
      return parts.first
          .substring(0, math.min(2, parts.first.length))
          .toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}
