import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../models/command_deck_models.dart';
import '../../models/social_engagement_models.dart';
import '../../models/athlete_identity_profile.dart';
import '../../models/game_mode_athlete.dart';
import '../../models/user_profile.dart';
import '../../models/challenge_hub_models.dart';
import '../../services/haptic_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// Professional Minimalist Executive Decision Center.
/// Replaces messy AI chip dumps with structured daily priorities,
/// a clean daily dock, and an organized shortcuts directory.
class CoachDecisionPriorities extends StatefulWidget {
  final CommandDeckSnapshot snapshot;
  final SocialEngagementSnapshot? social;
  final AthleteIdentityProfile? identity;
  final GameModeAthlete? gameAthlete;
  final UserProfile? profile;
  final ChallengeHubSnapshot? challenges;
  final Function(String) onOpenCard;
  final Function(String) onNavigate;

  const CoachDecisionPriorities({
    super.key,
    required this.snapshot,
    required this.social,
    required this.identity,
    required this.gameAthlete,
    required this.profile,
    required this.challenges,
    required this.onOpenCard,
    required this.onNavigate,
  });

  @override
  State<CoachDecisionPriorities> createState() =>
      _CoachDecisionPrioritiesState();
}

class _CoachDecisionPrioritiesState extends State<CoachDecisionPriorities> {
  bool _isShortcutsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final actions = widget.snapshot.priorityCards.isNotEmpty
        ? widget.snapshot.priorityCards.take(3).toList(growable: false)
        : CommandDeckSnapshot.fallback().priorityCards;

    final currentIdentity = widget.identity;
    final currentSocial = widget.social;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Daily action layer'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Recommended steps and direct actions for today'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF6E6E73),
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),

        // Main Priorities Container
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Identity & Season Badge Row (if available)
              if (currentIdentity != null) ...[
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(0xFFE5E5EA),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        currentIdentity.athleteType,
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF9F0A).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        currentIdentity.seasonTarget,
                        style: const TextStyle(
                          color: Color(0xFF9A4700),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // Priority Action Cards
              ...actions.map((card) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _InteractivePriorityActionCard(
                    card: card,
                    onOpen: () => widget.onOpenCard(card.id),
                  ),
                );
              }),

              // Club / Battle Brief (if available)
              if (currentSocial != null) ...[
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFE5E5EA),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF5856D6,
                          ).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          color: Color(0xFF5856D6),
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentSocial.rival?.displayName ??
                                  currentSocial.club.clubName,
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              currentSocial.rival?.summary ??
                                  currentSocial.club.summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF6E6E73),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Quick Launch Daily Dock
        _buildDailyDock(context),
        const SizedBox(height: 14),

        // Collapsible Directory of All Shortcuts
        _buildExpandableShortcuts(context),
      ],
    );
  }

  /// Clean Daily Dock for high-frequency actions
  Widget _buildDailyDock(BuildContext context) {
    final dockItems = [
      (
        route: 'liveRecord',
        icon: Icons.play_arrow_rounded,
        label: 'Record'.tr(context),
        accent: const Color(0xFF30D158),
      ),
      (
        route: 'addMeal',
        icon: Icons.restaurant_rounded,
        label: 'Meal'.tr(context),
        accent: const Color(0xFFFF9F0A),
      ),
      (
        route: 'trainingCalendar',
        icon: Icons.calendar_month_rounded,
        label: 'Calendar'.tr(context),
        accent: const Color(0xFF0A84FF),
      ),
      (
        route: 'challenges',
        icon: Icons.flag_rounded,
        label: 'Challenges'.tr(context),
        accent: const Color(0xFFFF5E3A),
      ),
      (
        route: 'cookbook',
        icon: Icons.menu_book_rounded,
        label: 'Cookbook'.tr(context),
        accent: const Color(0xFFBF5AF2),
      ),
      (
        route: 'wellnessDetail',
        icon: Icons.monitor_heart_rounded,
        label: 'Wellness',
        accent: const Color(0xFF30B0C7),
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              'Quick access'.tr(context),
              style: const TextStyle(
                color: Color(0xFF6E6E73),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: dockItems.map((item) {
              return _DockButton(
                item: item,
                onTap: () {
                  HapticService.selection();
                  widget.onNavigate(item.route);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  /// Collapsible Structured Directory of all shortcuts
  Widget _buildExpandableShortcuts(BuildContext context) {
    final groups = [
      (
        title: 'Training & Movement'.tr(context),
        icon: Icons.fitness_center_rounded,
        color: const Color(0xFFFF9F0A),
        items: [
          (
            route: 'trainingPlan',
            label: 'Training plan'.tr(context),
            icon: Icons.event_note_rounded,
          ),
          (
            route: 'liveRecord',
            label: 'Record activity'.tr(context),
            icon: Icons.play_arrow_rounded,
          ),
          (
            route: 'manualSession',
            label: 'Manual entry'.tr(context),
            icon: Icons.edit_note_rounded,
          ),
          (
            route: 'trainingCalendar',
            label: 'Training calendar'.tr(context),
            icon: Icons.calendar_month_rounded,
          ),
          (
            route: 'zoneCalibration',
            label: 'Zone calibration'.tr(context),
            icon: Icons.speed_rounded,
          ),
          (
            route: 'planExport',
            label: 'Plan export'.tr(context),
            icon: Icons.ios_share_rounded,
          ),
        ],
      ),
      (
        title: 'Nutrition & Recipes'.tr(context),
        icon: Icons.restaurant_rounded,
        color: const Color(0xFF30D158),
        items: [
          (
            route: 'addMeal',
            label: 'Log meal'.tr(context),
            icon: Icons.add_circle_outline_rounded,
          ),
          (
            route: 'cookbook',
            label: 'Cookbook'.tr(context),
            icon: Icons.menu_book_rounded,
          ),
          (
            route: 'barcode',
            label: 'Barcode scanner'.tr(context),
            icon: Icons.qr_code_scanner_rounded,
          ),
          (
            route: 'customFood',
            label: 'Custom foods'.tr(context),
            icon: Icons.edit_note_rounded,
          ),
          (
            route: 'recipeBuilder',
            label: 'Recipe builder'.tr(context),
            icon: Icons.restaurant_menu_rounded,
          ),
          (
            route: 'intakeCalculator',
            label: 'Intake calculator'.tr(context),
            icon: Icons.calculate_rounded,
          ),
          (
            route: 'nutritionTips',
            label: 'Nutrition tips'.tr(context),
            icon: Icons.lightbulb_rounded,
          ),
        ],
      ),
      (
        title: 'Game & Career'.tr(context),
        icon: Icons.sports_esports_rounded,
        color: const Color(0xFFFFD60A),
        items: [
          (
            route: 'gameWorld',
            label: '3D Campus'.tr(context),
            icon: Icons.public_rounded,
          ),
          (
            route: 'career',
            label: 'Career'.tr(context),
            icon: Icons.business_center_rounded,
          ),
          (
            route: 'gameChallenges',
            label: 'Game challenges'.tr(context),
            icon: Icons.bolt_rounded,
          ),
          (
            route: 'sponsor',
            label: 'Sponsors'.tr(context),
            icon: Icons.handshake_rounded,
          ),
          (
            route: 'talentTree',
            label: 'Talent tree'.tr(context),
            icon: Icons.account_tree_rounded,
          ),
          (
            route: 'achievements',
            label: 'Hall of fame'.tr(context),
            icon: Icons.emoji_events_rounded,
          ),
          (
            route: 'gameShop',
            label: 'Shop'.tr(context),
            icon: Icons.shopping_bag_rounded,
          ),
          (
            route: 'gameStats',
            label: 'Game stats'.tr(context),
            icon: Icons.query_stats_rounded,
          ),
        ],
      ),
      (
        title: 'Community & News'.tr(context),
        icon: Icons.groups_rounded,
        color: const Color(0xFF5856D6),
        items: [
          (
            route: 'socialFeed',
            label: 'Social feed'.tr(context),
            icon: Icons.dynamic_feed_rounded,
          ),
          (
            route: 'conquestMap',
            label: 'Conquest map'.tr(context),
            icon: Icons.map_rounded,
          ),
          (
            route: 'creatorMode',
            label: 'Widget Studio',
            icon: Icons.auto_awesome_rounded,
          ),
          (
            route: 'healthVault',
            label: 'Health vault'.tr(context),
            icon: Icons.biotech_rounded,
          ),
        ],
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          CyraFocusableTap(
            useMaterialInk: true,
            expand: true,
            expanded: _isShortcutsExpanded,
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              HapticService.selection();
              setState(() {
                _isShortcutsExpanded = !_isShortcutsExpanded;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.apps_rounded,
                      color: Color(0xFF1C1C1E),
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'All tools and shortcuts'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Direct access to training, nutrition, and logs'.tr(
                            context,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF6E6E73),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _isShortcutsExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Color(0xFF6E6E73),
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: _isShortcutsExpanded
                ? Container(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: groups.map((g) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    g.icon,
                                    color: AppTheme.resolveLightForeground(
                                      g.color,
                                      AppTheme.shellSurface,
                                      minRatio: 3.0,
                                    ),
                                    size: 13,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    g.title.toUpperCase(),
                                    style: TextStyle(
                                      color: AppTheme.resolveLightForeground(
                                        g.color,
                                        AppTheme.shellSurface,
                                        minRatio: 4.5,
                                      ),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final colWidth =
                                      (constraints.maxWidth - 8) / 2;
                                  return Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: g.items.map((item) {
                                      return SizedBox(
                                        width: colWidth,
                                        child: _ShortcutTile(
                                          item: item,
                                          color: g.color,
                                          onTap: () {
                                            HapticService.selection();
                                            widget.onNavigate(item.route);
                                          },
                                        ),
                                      );
                                    }).toList(),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Clean Minimalist Daily Dock Button
class _DockButton extends StatefulWidget {
  final ({String route, IconData icon, String label, Color accent}) item;
  final VoidCallback onTap;

  const _DockButton({required this.item, required this.onTap});

  @override
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;

    return CyraFocusableTap(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticService.selection();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: const Color(0xFFE5E5EA),
                    width: 0.8,
                  ),
                ),
                child: Center(
                  child: Icon(
                    item.icon,
                    color: AppTheme.resolveLightForeground(
                      item.accent,
                      AppTheme.shellBackground,
                      minRatio: 3.0,
                    ),
                    size: 21,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.label,
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Clean Minimalist Priority Action Card
class _InteractivePriorityActionCard extends StatefulWidget {
  final CommandDeckActionCard card;
  final VoidCallback onOpen;

  const _InteractivePriorityActionCard({
    required this.card,
    required this.onOpen,
  });

  @override
  State<_InteractivePriorityActionCard> createState() =>
      _InteractivePriorityActionCardState();
}

class _InteractivePriorityActionCardState
    extends State<_InteractivePriorityActionCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final card = widget.card;

    return CyraFocusableTap(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticService.selection();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onOpen,
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
          ),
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
                        AppTheme.shellBackground,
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
                        Text(
                          card.title.tr(),
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          card.headline.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppTheme.resolveLightForeground(
                              card.accent,
                              AppTheme.shellBackground,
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
              const SizedBox(height: 9),
              Text(
                card.summary.tr(),
                style: const TextStyle(
                  color: Color(0xFF6E6E73),
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Clean Minimalist Shortcut Tile
class _ShortcutTile extends StatefulWidget {
  final ({String route, String label, IconData icon}) item;
  final Color color;
  final VoidCallback onTap;

  const _ShortcutTile({
    required this.item,
    required this.color,
    required this.onTap,
  });

  @override
  State<_ShortcutTile> createState() => _ShortcutTileState();
}

class _ShortcutTileState extends State<_ShortcutTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticService.selection();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
          ),
          child: Row(
            children: [
              Icon(
                widget.item.icon,
                color: AppTheme.resolveLightForeground(
                  widget.color,
                  AppTheme.shellBackground,
                  minRatio: 3.0,
                ),
                size: 15,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.lightDisclosureChevronColor,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
