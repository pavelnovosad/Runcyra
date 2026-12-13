import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../localization/app_strings.dart';

/// Achievement gallery screen.
///
/// Displays all achievements grouped by category. Each card shows:
///   • Icon + rarity colour border (common/rare/epic/legendary)
///   • Title and description
///   • Progress bar for progressive achievements
///   • Unlock date for completed ones
///
/// On init, sends `request_achievements` to Unity and refreshes
/// when `achievements_data` arrives.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key, required this.data});
  final AchievementsData data;

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late AchievementsData _data;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  @override
  void initState() {
    super.initState();
    _data = widget.data;
    _bridgeSub = UnityBridge.instance.stream.listen(_onBridgeMessage);
    unawaited(UnityBridge.instance.send('request_achievements', {}));
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    super.dispose();
  }

  void _onBridgeMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String? ?? '';
    if ((type == 'achievements_data' || type == 'achievements') && mounted) {
      setState(() => _data = AchievementsData.fromBridge(msg));
    }
  }

  AchievementsData get data => _data;

  // ── Rarity colour ──────────────────────────────────────────────────────────
  Color _rarityColour(String rarity) => switch (rarity.toLowerCase()) {
    'legendary' => AppTheme.goldAccent,
    'epic' => AppTheme.purpleAccent,
    'rare' => AppTheme.cyanAccent,
    _ => AppTheme.greenAccent, // common
  };

  String _rarityLabel(String rarity) => switch (rarity.toLowerCase()) {
    'legendary' => 'LEGENDARY'.tr(),
    'epic' => 'EPIC'.tr(),
    'rare' => 'RARE'.tr(),
    _ => 'COMMON'.tr(),
  };

  @override
  Widget build(BuildContext context) {
    final unlocked = data.achievements.where((a) => a.unlocked).length;
    final total = data.achievements.length;

    // Group by category
    final Map<String, List<AchievementData>> groups = {};
    for (final a in data.achievements) {
      groups.putIfAbsent(a.category, () => []).add(a);
    }

    return CyraScaffold(
      variant: AppBackgroundVariant.arena,
      hueShift: 0.1,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'ACHIEVEMENTS'.tr(),
            eyebrow: total > 0
                ? '{unlocked} OF {total} UNLOCKED'.trWith({
                    'unlocked': unlocked,
                    'total': total,
                  })
                : null,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: CyraBadge(
                    label: '$unlocked / $total',
                    accent: AppTheme.goldAccent,
                    compact: true,
                  ),
                ),
              ),
            ],
          ),
          SliverToBoxAdapter(child: _buildProgressHeader(unlocked, total)),
          if (data.achievements.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CyraEmptyState(
                  icon: Icons.emoji_events_rounded,
                  title: 'No achievements found'.tr(),
                  message:
                      'Race and complete training sessions to unlock honors and awards.'
                          .tr(),
                ),
              ),
            )
          else
            ...groups.entries.expand(
              (entry) => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: _buildCategoryHeader(entry.key),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.builder(
                    itemCount: entry.value.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildAchievementCard(entry.value[index]),
                      );
                    },
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
              ],
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  // ── Global progress header ─────────────────────────────────────────────────
  Widget _buildProgressHeader(int unlocked, int total) {
    final progress = total > 0 ? unlocked / total : 0.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: CyraCard(
        elevation: CyraElevation.e2,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CyraBadge(
                  label: 'CAREER HONORS'.tr(),
                  accent: AppTheme.goldAccent,
                  compact: true,
                ),
                const Spacer(),
                Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '{unlocked} OF {total} UNLOCKED'.trWith({
                'unlocked': unlocked,
                'total': total,
              }),
              style: TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            CyraProgressBar(
              progress: progress,
              accent: AppTheme.goldAccent,
              height: 8,
            ),
          ],
        ),
      ),
    );
  }

  // ── Category header ────────────────────────────────────────────────────────
  Widget _buildCategoryHeader(String category) => CyraSectionHeader(
    title: _categoryLabel(category),
    accent: AppTheme.cyanAccent,
  );

  // ── Achievement card ───────────────────────────────────────────────────────
  Widget _buildAchievementCard(AchievementData a) {
    final colour = _rarityColour(a.rarity);
    final locked = !a.unlocked;

    Widget card = CyraCard(
      radius: 20,
      elevation: a.unlocked ? CyraElevation.e2 : CyraElevation.e1,
      padding: const EdgeInsets.all(16),
      onTap: () => _showAchievementDetails(context, a),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon container
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colour.withValues(alpha: a.unlocked ? 0.15 : 0.05),
              shape: BoxShape.circle,
              border: Border.all(
                color: colour.withValues(alpha: a.unlocked ? 0.45 : 0.15),
                width: 1.5,
              ),
            ),
            child: Icon(
              _categoryIcon(a.category),
              color: a.unlocked ? colour : AppTheme.shellMuted,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          // Text + progress
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        a.title.tr(),
                        style: TextStyle(
                          color: a.unlocked
                              ? Colors.white
                              : AppTheme.shellMuted,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CyraBadge(
                      label: _rarityLabel(a.rarity),
                      accent: colour,
                      compact: true,
                      variant: a.unlocked
                          ? CyraBadgeVariant.solid
                          : CyraBadgeVariant.subtle,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  a.description.tr(),
                  style: TextStyle(
                    color: a.unlocked
                        ? AppTheme.shellMuted
                        : AppTheme.shellMuted.withValues(alpha: 0.6),
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
                // Progress bar for progressive achievements
                if (a.targetValue > 1) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CyraProgressBar(
                          progress: (a.currentValue / a.targetValue).clamp(
                            0.0,
                            1.0,
                          ),
                          accent: colour,
                          height: 6,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${a.currentValue}/${a.targetValue}',
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
                // Unlock date
                if (a.unlocked && a.unlockedDate.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        size: 13,
                        color: colour,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Unlocked {date}'.trWith({'date': a.unlockedDate}),
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          // Checkmark
          if (a.unlocked)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colour.withValues(alpha: 0.15),
                ),
                child: Icon(
                  Icons.check_circle_rounded,
                  color: colour,
                  size: 20,
                ),
              ),
            ),
        ],
      ),
    );

    if (locked) {
      card = Opacity(opacity: 0.55, child: card);
    }

    return card;
  }

  void _showAchievementDetails(BuildContext context, AchievementData a) {
    if (a.unlocked) {
      if (a.rarity == 'legendary' || a.rarity == 'epic') {
        HapticService.heavy();
      } else {
        HapticService.selection();
      }
    } else {
      HapticService.light();
    }

    final colour = _rarityColour(a.rarity);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xF2091426),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(
                color: colour.withValues(alpha: 0.4),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: colour.withValues(alpha: 0.2),
                  blurRadius: 30,
                  spreadRadius: 2,
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag Handle
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                // Glowing Icon Ring
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colour.withValues(alpha: a.unlocked ? 0.2 : 0.08),
                    border: Border.all(
                      color: colour.withValues(alpha: a.unlocked ? 0.7 : 0.25),
                      width: 2,
                    ),
                    boxShadow: a.unlocked
                        ? [
                            BoxShadow(
                              color: colour.withValues(alpha: 0.35),
                              blurRadius: 16,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    _categoryIcon(a.category),
                    color: a.unlocked ? colour : AppTheme.shellMuted,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  a.title.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CyraBadge(
                      label: _rarityLabel(a.rarity),
                      accent: colour,
                      variant: a.unlocked
                          ? CyraBadgeVariant.solid
                          : CyraBadgeVariant.subtle,
                    ),
                    const SizedBox(width: 8),
                    CyraBadge(
                      label: _categoryLabel(a.category),
                      accent: AppTheme.cyanAccent,
                      variant: CyraBadgeVariant.subtle,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  a.description.tr(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                if (a.targetValue > 1) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'PROGRESS'.tr(),
                              style: TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${a.currentValue} / ${a.targetValue}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        CyraProgressBar(
                          progress: (a.currentValue / a.targetValue).clamp(
                            0.0,
                            1.0,
                          ),
                          accent: colour,
                          height: 8,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      a.unlocked
                          ? Icons.check_circle_rounded
                          : Icons.lock_outline_rounded,
                      color: a.unlocked ? colour : AppTheme.shellMuted,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      a.unlocked
                          ? (a.unlockedDate.isNotEmpty
                                ? 'Unlocked: {date}'.trWith({
                                    'date': a.unlockedDate,
                                  })
                                : 'COMPLETED'.tr())
                          : 'NOT YET UNLOCKED'.tr(),
                      style: TextStyle(
                        color: a.unlocked ? colour : AppTheme.shellMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: CyraButton(
                    label: 'Close'.tr(),
                    variant: CyraButtonVariant.ghost,
                    accent: colour,
                    onPressed: () {
                      HapticService.selection();
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  static String _categoryLabel(String cat) => switch (cat.toLowerCase()) {
    'racing' => 'RACING'.tr(),
    'training' => 'TRAINING'.tr(),
    'season' => 'SEASON'.tr(),
    'social' => 'COMMUNITY'.tr(),
    'milestones' => 'MILESTONES'.tr(),
    _ => cat.toUpperCase(),
  };

  static IconData _categoryIcon(String cat) => switch (cat) {
    'racing' => Icons.directions_run,
    'training' => Icons.fitness_center,
    'season' => Icons.emoji_events_outlined,
    'social' => Icons.people_outline,
    'milestones' => Icons.star_outline,
    _ => Icons.military_tech_outlined,
  };
}

// ── Data models ────────────────────────────────────────────────────────────────
class AchievementData {
  const AchievementData({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.rarity,
    required this.unlocked,
    required this.currentValue,
    required this.targetValue,
    required this.unlockedDate,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String rarity; // 'common' | 'rare' | 'epic' | 'legendary'
  final bool unlocked;
  final int currentValue;
  final int targetValue; // 1 for binary achievements
  final String unlockedDate; // empty if locked

  factory AchievementData.fromMap(Map<String, dynamic> m) => AchievementData(
    id: m['id'] as String? ?? '',
    title: m['title'] as String? ?? 'Unknown',
    description: m['description'] as String? ?? '',
    category: m['category'] as String? ?? 'milestones',
    rarity: m['rarity'] as String? ?? 'common',
    unlocked: m['unlocked'] as bool? ?? false,
    currentValue: (m['currentValue'] as num?)?.toInt() ?? 0,
    targetValue: (m['targetValue'] as num?)?.toInt() ?? 1,
    unlockedDate: m['unlockedDate'] as String? ?? '',
  );
}

class AchievementsData {
  const AchievementsData({required this.achievements});
  final List<AchievementData> achievements;

  factory AchievementsData.fromBridge(Map<String, dynamic> p) {
    final raw = p['achievements'] as List<dynamic>? ?? [];
    return AchievementsData(
      achievements: raw
          .map((e) => AchievementData.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// Fallback: build a canonical achievement list from game state fields
  /// when the bridge doesn't send a full list yet.
  factory AchievementsData.fromGameState({
    required int wins,
    required int fans,
    required int prestige,
    required bool hasPb,
  }) {
    return AchievementsData(
      achievements: [
        AchievementData(
          id: 'first_win',
          title: 'First Victory'.tr(),
          category: 'racing',
          description: 'Win your first career race.'.tr(),
          rarity: 'rare',
          unlocked: wins >= 1,
          currentValue: wins.clamp(0, 1),
          targetValue: 1,
          unlockedDate: '',
        ),
        AchievementData(
          id: 'five_wins',
          title: 'In Form'.tr(),
          category: 'racing',
          description: 'Win 5 races in total.'.tr(),
          rarity: 'epic',
          unlocked: wins >= 5,
          currentValue: wins.clamp(0, 5),
          targetValue: 5,
          unlockedDate: '',
        ),
        AchievementData(
          id: 'fans_100',
          title: 'Local Hero'.tr(),
          category: 'social',
          description: 'Gain 100 fans in the community.'.tr(),
          rarity: 'common',
          unlocked: fans >= 100,
          currentValue: fans.clamp(0, 100),
          targetValue: 100,
          unlockedDate: '',
        ),
        AchievementData(
          id: 'fans_1000',
          title: 'Rising Star'.tr(),
          category: 'social',
          description: 'Reach 1,000 fans.'.tr(),
          rarity: 'rare',
          unlocked: fans >= 1000,
          currentValue: fans.clamp(0, 1000),
          targetValue: 1000,
          unlockedDate: '',
        ),
        AchievementData(
          id: 'prestige_5',
          title: 'Getting Serious'.tr(),
          category: 'milestones',
          description: 'Reach prestige level 5.'.tr(),
          rarity: 'rare',
          unlocked: prestige >= 5,
          currentValue: prestige.clamp(0, 5),
          targetValue: 5,
          unlockedDate: '',
        ),
        AchievementData(
          id: 'personal_best',
          title: 'Personal Best'.tr(),
          category: 'racing',
          description: 'Set a new personal best (PB).'.tr(),
          rarity: 'common',
          unlocked: hasPb,
          currentValue: hasPb ? 1 : 0,
          targetValue: 1,
          unlockedDate: '',
        ),
      ],
    );
  }
}
