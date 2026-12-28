import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/team_challenge.dart';
import '../../services/community/team_challenge_service.dart';
import '../../theme/app_motion.dart';
import '../cyra/cyra_card.dart';
import '../effects/liquid_wave_progress.dart';

/// Interactive team challenge card with realtime progress.
///
/// Displays the challenge title, live progress bar, contributor avatars,
/// and a "Contribute" button for authenticated users.
class InteractiveTeamChallengeCard extends StatefulWidget {
  const InteractiveTeamChallengeCard({
    super.key,
    required this.challenge,
    this.displayName = 'Athlete',
    this.onContributed,
  });

  final TeamChallenge challenge;
  final String displayName;
  final VoidCallback? onContributed;

  @override
  State<InteractiveTeamChallengeCard> createState() =>
      _InteractiveTeamChallengeCardState();
}

class _InteractiveTeamChallengeCardState
    extends State<InteractiveTeamChallengeCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isContributing = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Color get _accentColor {
    if (widget.challenge.isCompleted) return const Color(0xFF22C55E);
    if (widget.challenge.progress > 0.75) return const Color(0xFF38BDF8);
    if (widget.challenge.progress > 0.4) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  String get _statusEmoji {
    if (widget.challenge.isCompleted) return '🎉';
    if (widget.challenge.progress > 0.75) return '🔥';
    if (widget.challenge.progress > 0.4) return '💪';
    return '🏁';
  }

  Future<void> _handleContribute() async {
    if (_isContributing) return;
    setState(() => _isContributing = true);

    // Play celebrate animation (skip when reduced motion is active)
    if (!AppMotion.reduced(context)) {
      _pulseController.forward().then((_) => _pulseController.reverse());
    }

    // For now, add a mock contribution — in production this links to a training session
    final success = await TeamChallengeService.instance.contribute(
      challengeId: widget.challenge.id,
      value: 1.0,
      displayName: widget.displayName,
    );

    if (mounted) {
      setState(() => _isContributing = false);

      if (success) {
        widget.onContributed?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Příspěvek zaznamenán! 🏃'),
            backgroundColor: _accentColor.withValues(alpha: 0.9),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final challenge = widget.challenge;

    return CyraCard(
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header row ──────────────────────────────────────────────
          Row(
            children: [
              ExcludeSemantics(
                child: Text(_statusEmoji, style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      challenge.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    if (challenge.description != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        challenge.description!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _accentColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  challenge.rewardLabel,
                  style: TextStyle(
                    color: _accentColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ── Progress bar ────────────────────────────────────────────
          ScaleTransition(
            scale: _pulseAnimation,
            child: LiquidWaveProgressIndicator(
              value: challenge.progress,
              height: 12,
              borderRadius: 7.0,
              glowColor: _accentColor,
              waveColor: _accentColor.withValues(alpha: 0.65),
            ),
          ),

          const SizedBox(height: 8),

          // ── Progress text row ───────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                challenge.progressLabel,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              Text(
                challenge.isCompleted
                    ? 'Hotovo!'
                    : '${challenge.daysRemaining}d zbývá',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
            ],
          ),

          // ── Contributor avatars ─────────────────────────────────────
          if (challenge.contributions.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 30,
              child: Row(
                children: [
                  // Stacked avatar chips (max 5)
                  ...challenge.contributions
                      .take(5)
                      .toList()
                      .asMap()
                      .entries
                      .map((entry) {
                        final c = entry.value;
                        final offset = entry.key * 20.0;
                        return Transform.translate(
                          offset: Offset(offset, 0),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: _accentColor.withValues(alpha: 0.22),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF0D0D1A),
                                width: 2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              c.displayName.isNotEmpty
                                  ? c.displayName[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: _accentColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        );
                      }),
                  if (challenge.contributions.length > 5)
                    Padding(
                      padding: EdgeInsets.only(
                        left: challenge.contributions.take(5).length * 20.0 + 6,
                      ),
                      child: Text(
                        '+${challenge.contributions.length - 5} dalších',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],

          // ── Contribute button (only for active, not completed) ──────
          if (challenge.isActive && !challenge.isCompleted) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isContributing ? null : _handleContribute,
                icon: _isContributing
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: Semantics(
                          liveRegion: true,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Loading'.tr(),
                            color: _accentColor,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.add_circle_outline,
                        color: _accentColor,
                        size: 18,
                      ),
                label: Text(
                  _isContributing ? 'Odesílám...' : 'Přispět k výzvě',
                  style: TextStyle(
                    color: _accentColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentColor.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: _accentColor.withValues(alpha: 0.25),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
