import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../models/command_deck_models.dart';
import '../../services/haptic_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// Professional Minimalist Priority Launches Hub.
/// Contextual module recommendations based on current athlete state.
class PriorityLaunchesHub extends StatelessWidget {
  final CommandDeckSnapshot snapshot;
  final Function(String) onOpenCard;

  const PriorityLaunchesHub({
    super.key,
    required this.snapshot,
    required this.onOpenCard,
  });

  @override
  Widget build(BuildContext context) {
    final priorityCards =
        (snapshot.priorityCards.isNotEmpty
                ? snapshot.priorityCards
                : CommandDeckSnapshot.fallback().priorityCards)
            .take(6)
            .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Recommended modules'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Launch modules directly for the current phase of your day'.tr(
                  context,
                ),
                style: const TextStyle(
                  color: Color(0xFF6E6E73),
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 720 ? 2 : 1;
            final width = (constraints.maxWidth - 10 * (columns - 1)) / columns;

            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: priorityCards
                  .map((card) {
                    return SizedBox(
                      width: width,
                      child: _PriorityLaunchTile(
                        card: card,
                        onOpen: () => onOpenCard(card.id),
                      ),
                    );
                  })
                  .toList(growable: false),
            );
          },
        ),
      ],
    );
  }
}

/// Tactile High-Craft Priority Launch Card
class _PriorityLaunchTile extends StatefulWidget {
  final CommandDeckActionCard card;
  final VoidCallback onOpen;

  const _PriorityLaunchTile({required this.card, required this.onOpen});

  @override
  State<_PriorityLaunchTile> createState() => _PriorityLaunchTileState();
}

class _PriorityLaunchTileState extends State<_PriorityLaunchTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final card = widget.card;

    return CyraFocusableTap(
      onTapDown: (_) {
        HapticService.selection();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onOpen,
      child: AnimatedScale(
        scale: _isPressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: card.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        card.icon,
                        color: AppTheme.resolveLightForeground(
                          card.accent,
                          AppTheme.shellSurface,
                          tintAlpha: 0.12,
                          minRatio: 3.0,
                        ),
                        size: 19,
                      ),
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
                                  card.title.tr(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              if (card.priorityLabel.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6.5,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF2F2F7),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    card.priorityLabel.tr(),
                                    style: TextStyle(
                                      color: AppTheme.resolveLightForeground(
                                        card.accent,
                                        AppTheme.shellBackground,
                                        minRatio: 4.5,
                                      ),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            card.headline.tr(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.resolveLightForeground(
                                card.accent,
                                AppTheme.shellSurface,
                                minRatio: 4.5,
                              ),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.lightDisclosureChevronColor,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  card.summary.tr(),
                  style: const TextStyle(
                    color: Color(0xFF6E6E73),
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (card.progressLabel.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: card.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        card.progressLabel.tr(),
                        style: const TextStyle(
                          color: Color(0xFF6E6E73),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
