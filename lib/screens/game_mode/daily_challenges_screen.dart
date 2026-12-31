import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/app_mode_icon.dart';
import '../../widgets/cyra/cyra.dart';

/// Daily & Weekly Challenges screen.
///
/// Receives challenge data from Unity bridge state_update or a direct
/// `challenges_update` message. Displays progress bars and claim buttons.
///
/// Challenge structure mirrors DailyChallengeService.cs:
///   Daily (3 per day, resets midnight UTC):
///     - break_pb, win_race, top3_finish, reaction_under_135,
///       train_session, spend_coins, earn_fans, reach_speed, combo_x3,
///       complete_meet
///   Weekly (4 per week, resets Monday):
///     - season_podiums_3, fans_milestone, pb_margin, train_4_sessions
///
/// Sending claim to Unity: `claim_challenge` with {type, challengeId}
class DailyChallengesScreen extends StatefulWidget {
  const DailyChallengesScreen({super.key, required this.challenges});
  final List<ChallengeData> challenges;

  @override
  State<DailyChallengesScreen> createState() => _DailyChallengesScreenState();
}

class _DailyChallengesScreenState extends State<DailyChallengesScreen>
    with SingleTickerProviderStateMixin {
  // ── Design tokens ─────────────────────────────────────────────────────────────
  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _purple = Color(0xFFBB6EFF);
  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);

  late final TabController _tabCtrl;
  late List<ChallengeData> _challenges;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _challenges = List.of(widget.challenges);
    _bridgeSub = UnityBridge.instance.stream.listen(_onBridgeMessage);
    unawaited(UnityBridge.instance.send('request_challenges', {}));
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    _tabCtrl.dispose();
    super.dispose();
  }

  void _onBridgeMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String? ?? '';
    if (type == 'challenges_data' && mounted) {
      final raw = msg['challenges'] as List<dynamic>? ?? [];
      setState(() {
        _challenges = raw
            .map((e) => ChallengeData.fromMap(e as Map<String, dynamic>))
            .toList();
      });
    }
  }

  List<ChallengeData> get _daily =>
      _challenges.where((c) => c.type == 'daily').toList();
  List<ChallengeData> get _weekly =>
      _challenges.where((c) => c.type == 'weekly').toList();

  // ── Build ─────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final dailyComplete = _daily.where((c) => c.completed).length;
    final weeklyComplete = _weekly.where((c) => c.completed).length;
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      body: SafeArea(
        top: false,
        child: CyraFocusVisibilityScope(
          topObscuredHeight:
              MediaQuery.paddingOf(context).top + kToolbarHeight + 48.0,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.paddingOf(context).top + kToolbarHeight + 16,
                  16,
                  12,
                ),
                child: _buildHeroCard(
                  dailyComplete: dailyComplete,
                  weeklyComplete: weeklyComplete,
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabCtrl,
                  children: [
                    _buildList(
                      _daily,
                      emptyMsg: 'No daily challenges available',
                    ),
                    _buildList(
                      _weekly,
                      emptyMsg: 'No weekly challenges available',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final dailyComplete = _daily.where((c) => c.completed).length;
    final weeklyComplete = _weekly.where((c) => c.completed).length;

    return AppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: _text,
      elevation: 0,
      scrolledUnderElevation: 0,
      flexibleSpace: const AppTopChromeVeil(tint: Color(0xFF08111D)),
      leadingWidth: 64,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: PremiumIconButton(
          icon: Icons.arrow_back_rounded,
          tooltip: 'Back'.tr(context),
          onPressed: () => Navigator.of(context).maybePop(),
          accent: _cyan,
          background: const Color(0xFF09111D),
        ),
      ),
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'CHALLENGES'.tr(),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            fontSize: 15,
          ),
        ),
      ),
      bottom: TabBar(
        controller: _tabCtrl,
        onTap: (_) => HapticService.selection(),
        indicatorColor: _cyan,
        labelColor: _cyan,
        unselectedLabelColor: _sub,
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        tabs: [
          Tab(
            text:
                '${'DAILY'.tr()} (${_daily.isNotEmpty ? '$dailyComplete/${_daily.length}' : '0'})',
          ),
          Tab(
            text:
                '${'WEEKLY'.tr()} (${_weekly.isNotEmpty ? '$weeklyComplete/${_weekly.length}' : '0'})',
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard({
    required int dailyComplete,
    required int weeklyComplete,
  }) {
    return CyraCard(
      tone: CyraCardTone.dark,
      elevation: CyraElevation.e2,
      glow: _cyan,
      radius: 26,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _cyan.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _cyan.withValues(alpha: 0.28)),
                ),
                child: const Icon(
                  Icons.military_tech_rounded,
                  color: _cyan,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Mission Pressure'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Daily and weekly challenges should feel like a live mission board, not a passive checklist. This is where return pressure stays visible between meets.'
                .tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              height: 1.42,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CyraBadge(
                label: 'Daily {completed}/{total}'.trWith({
                  'completed': '$dailyComplete',
                  'total': '${_daily.length}',
                }),
                accent: _cyan,
                variant: CyraBadgeVariant.glow,
              ),
              CyraBadge(
                label: 'Weekly {completed}/{total}'.trWith({
                  'completed': '$weeklyComplete',
                  'total': '${_weekly.length}',
                }),
                accent: _purple,
                variant: CyraBadgeVariant.glow,
              ),
              CyraBadge(
                label: '{count} to claim'.trWith({
                  'count': '${_challenges.where((c) => c.claimable).length}',
                }),
                accent: _gold,
                variant: CyraBadgeVariant.solid,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Challenge list ────────────────────────────────────────────────────────────
  Widget _buildList(List<ChallengeData> list, {required String emptyMsg}) {
    // If all challenges are still empty (awaiting bridge response) show spinner
    if (_challenges.isEmpty) {
      return Center(
        child: Semantics(
          liveRegion: true,
          child: CircularProgressIndicator(
            color: _cyan,
            semanticsLabel: 'Loading'.tr(),
          ),
        ),
      );
    }
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: CyraEmptyState(
            title: emptyMsg.tr(),
            icon: Icons.track_changes_rounded,
            accent: _sub,
            compact: true,
          ),
        ),
      );
    }

    final completed = list.where((c) => c.completed).toList();
    final active = list.where((c) => !c.completed).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (active.isNotEmpty) ...[
          ...active.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ChallengeCard(challenge: c, onClaim: () => _claim(c)),
            ),
          ),
        ],
        if (completed.isNotEmpty) ...[
          const SizedBox(height: 16),
          CyraSectionHeader(
            title: 'COMPLETED'.tr(),
            accent: const Color(0xFF44CC88),
          ),
          const SizedBox(height: 4),
          ...completed.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ChallengeCard(challenge: c, onClaim: null, dimmed: true),
            ),
          ),
        ],
        const SizedBox(height: 24),
        _buildResetInfo(list.first.type),
      ],
    );
  }

  Widget _buildResetInfo(String type) {
    final now = DateTime.now().toUtc();
    final String resetLabel;
    if (type == 'daily') {
      final nextMidnight = DateTime.utc(now.year, now.month, now.day + 1);
      final diff = nextMidnight.difference(now);
      final h = diff.inHours;
      final m = diff.inMinutes % 60;
      resetLabel = 'Reset in {h}h {m}m'.trWith({'h': '$h', 'm': '$m'});
    } else {
      final daysToMonday = (8 - now.weekday) % 7;
      resetLabel = 'Reset in {days} days'.trWith({
        'days': '${daysToMonday == 0 ? 7 : daysToMonday}',
      });
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.timer_outlined, color: AppTheme.shellMuted, size: 14),
        const SizedBox(width: 6),
        Text(
          resetLabel,
          style: const TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 12,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  // ── Claim ─────────────────────────────────────────────────────────────────────
  void _claim(ChallengeData c) {
    if (!c.claimable) return;
    setState(() {
      final idx = _challenges.indexWhere((x) => x.id == c.id);
      if (idx >= 0) {
        _challenges[idx] = c.copyWith(completed: true, claimable: false);
      }
    });
    HapticService.success();

    UnityBridge.instance.send('claim_challenge', {
      'challengeType': c.type,
      'challengeId': c.id,
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF131920),
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF44CC88), size: 18),
            const SizedBox(width: 8),
            Text(
              '{challenge} claimed! +{xp} XP  +{coins}🪙'.trWith({
                'challenge': c.label.tr(),
                'xp': c.xpReward,
                'coins': c.coinReward,
              }),
              style: const TextStyle(
                color: Color(0xFFE8EDF4),
                fontSize: 12,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
      ),
    );
  }
}

// ── Challenge card ─────────────────────────────────────────────────────────────
class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.onClaim,
    this.dimmed = false,
  });
  final ChallengeData challenge;
  final VoidCallback? onClaim;
  final bool dimmed;

  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _green = Color(0xFF44CC88);
  static const _purple = Color(0xFFBB6EFF);
  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);

  Color get _accentColor => challenge.type == 'weekly' ? _purple : _cyan;

  @override
  Widget build(BuildContext context) {
    final progress =
        challenge.progress / challenge.target.clamp(1, double.infinity);
    final canClaim = challenge.claimable && onClaim != null;
    final activeAccent = canClaim
        ? _green
        : (challenge.completed ? _green : _accentColor);

    return Opacity(
      opacity: dimmed ? 0.55 : 1.0,
      child: CyraCard(
        tone: CyraCardTone.dark,
        elevation: canClaim ? CyraElevation.e2 : CyraElevation.e1,
        glow: canClaim ? _green : null,
        padding: const EdgeInsets.all(16),
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                CyraBadge(
                  label: challenge.type.toUpperCase().tr(),
                  accent: _accentColor,
                  variant: CyraBadgeVariant.subtle,
                ),
                const Spacer(),
                // Rewards
                Row(
                  children: [
                    CyraBadge(
                      label: '+${challenge.xpReward} XP',
                      accent: _cyan,
                      variant: CyraBadgeVariant.subtle,
                    ),
                    const SizedBox(width: 6),
                    CyraBadge(
                      label: '+${challenge.coinReward} 🪙',
                      accent: _gold,
                      variant: CyraBadgeVariant.subtle,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Label
            Text(
              challenge.label.tr(),
              style: const TextStyle(
                color: _text,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            if (challenge.desc.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                challenge.desc.tr(),
                style: const TextStyle(color: _sub, fontSize: 12, height: 1.4),
              ),
            ],
            const SizedBox(height: 14),
            // Progress bar
            Row(
              children: [
                Expanded(
                  child: CyraProgressBar(
                    progress: progress.clamp(0.0, 1.0),
                    accent: activeAccent,
                    height: 6,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${challenge.progress.toInt()}/${challenge.target.toInt()}',
                  style: TextStyle(
                    color: challenge.completed ? _green : _sub,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            // Claim button
            if (canClaim) ...[
              const SizedBox(height: 14),
              CyraButton(
                label: 'CLAIM REWARD'.tr(),
                icon: Icons.redeem_rounded,
                accent: _green,
                expand: true,
                onPressed: onClaim,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Data model ─────────────────────────────────────────────────────────────────
class ChallengeData {
  const ChallengeData({
    required this.id,
    required this.type,
    required this.label,
    required this.desc,
    required this.progress,
    required this.target,
    required this.xpReward,
    required this.coinReward,
    required this.completed,
    required this.claimable,
  });

  final String id;
  final String type; // 'daily' | 'weekly'
  final String label;
  final String desc;
  final double progress;
  final double target;
  final int xpReward;
  final int coinReward;
  final bool completed;
  final bool claimable; // completed but not yet claimed

  ChallengeData copyWith({bool? completed, bool? claimable}) => ChallengeData(
    id: id,
    type: type,
    label: label,
    desc: desc,
    progress: progress,
    target: target,
    xpReward: xpReward,
    coinReward: coinReward,
    completed: completed ?? this.completed,
    claimable: claimable ?? this.claimable,
  );

  factory ChallengeData.fromMap(Map<String, dynamic> m) => ChallengeData(
    id: m['id'] as String? ?? '',
    type: m['type'] as String? ?? 'daily',
    label: m['label'] as String? ?? '',
    desc: m['desc'] as String? ?? '',
    progress: (m['progress'] as num?)?.toDouble() ?? 0,
    target: (m['target'] as num?)?.toDouble() ?? 1,
    xpReward: (m['xpReward'] as num?)?.toInt() ?? 0,
    coinReward: (m['coinReward'] as num?)?.toInt() ?? 0,
    completed: m['completed'] as bool? ?? false,
    claimable: m['claimable'] as bool? ?? false,
  );
}
