import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../cyra/modal_semantics_scope.dart';

import '../../localization/app_strings.dart';
import '../../models/gamification/streak_wager_models.dart';
import '../../models/user_profile.dart';
import '../../services/gamification/streak_wager_service.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Modal dialog allowing the runner to place an XP discipline wager for the week.
class StreakWagerModal extends StatefulWidget {
  const StreakWagerModal({
    super.key,
    required this.profile,
    this.onWagerPlaced,
  });

  final UserProfile profile;
  final ValueChanged<StreakWager>? onWagerPlaced;

  static Future<void> show(
    BuildContext context, {
    required UserProfile profile,
    ValueChanged<StreakWager>? onWagerPlaced,
  }) {
    HapticService.selection();
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Streak wager'.tr(context),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableVerticalScroll: true,
      builder: (_) =>
          StreakWagerModal(profile: profile, onWagerPlaced: onWagerPlaced),
    );
  }

  @override
  State<StreakWagerModal> createState() => _StreakWagerModalState();
}

class _StreakWagerModalState extends State<StreakWagerModal> {
  int _selectedStake = 50;
  int _selectedWorkouts = 4;
  bool _isSubmitting = false;

  final _stakeOptions = const [25, 50, 100, 250];
  final _workoutOptions = const [3, 4, 5, 6];

  @override
  Widget build(BuildContext context) {
    final potentialReward = _selectedStake * 2;
    final canAfford = widget.profile.totalXp >= _selectedStake;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 34),
        decoration: BoxDecoration(
          color: const Color(0xFF0A0B0E).withValues(alpha: 0.95),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Grabber
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Hero Title
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF30D158).withValues(alpha: 0.14),
                    border: Border.all(
                      color: const Color(0xFF30D158).withValues(alpha: 0.35),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF30D158).withValues(alpha: 0.2),
                        blurRadius: 14,
                        spreadRadius: -2,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.track_changes_rounded,
                      color: Color(0xFF30D158),
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Discipline wager'.tr(context),
                          style: const TextStyle(
                            fontFamily: 'SF Pro Display',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Commit to your workouts and double your XP'.tr(
                          context,
                        ),
                        style: TextStyle(
                          fontFamily: 'SF Pro Text',
                          fontSize: 12.5,
                          color: AppTheme.shellMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Workouts Target Selector
            Text(
              'How many workouts will you finish this week?'.tr(context),
              style: const TextStyle(
                fontFamily: 'SF Pro Display',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: _workoutOptions.map((count) {
                  final isSelected = _selectedWorkouts == count;
                  return Expanded(
                    child: CyraFocusableTap(
                      selected: isSelected,
                      inMutuallyExclusiveGroup: true,
                      onTap: () {
                        HapticService.selection();
                        setState(() => _selectedWorkouts = count);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF30D158).withValues(alpha: 0.2)
                              : Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF30D158)
                                : Colors.white.withValues(alpha: 0.08),
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '{count} runs'
                                .tr(context)
                                .replaceAll('{count}', '$count'),
                            style: TextStyle(
                              fontFamily: 'SF Pro Display',
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? Colors.white
                                  : AppTheme.shellMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),

            // Stake XP Selector
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'XP wager amount'.tr(context),
                  style: const TextStyle(
                    fontFamily: 'SF Pro Display',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'You have {xp} XP'
                      .tr(context)
                      .replaceAll('{xp}', '${widget.profile.totalXp}'),
                  style: TextStyle(
                    fontFamily: 'SF Pro Text',
                    fontSize: 12,
                    color: AppTheme.shellMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: _stakeOptions.map((stake) {
                  final isSelected = _selectedStake == stake;
                  final affordable = widget.profile.totalXp >= stake;

                  return Expanded(
                    child: CyraFocusableTap(
                      selected: isSelected,
                      inMutuallyExclusiveGroup: true,
                      exposeDisabledSemantics: true,
                      expand: true,
                      onTap: affordable
                          ? () {
                              HapticService.selection();
                              setState(() => _selectedStake = stake);
                            }
                          : null,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFFF9500).withValues(alpha: 0.2)
                              : Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFFF9500)
                                : Colors.white.withValues(alpha: 0.08),
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '$stake XP',
                            style: TextStyle(
                              fontFamily: 'SF Pro Display',
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: affordable
                                  ? (isSelected
                                        ? Colors.white
                                        : AppTheme.shellMuted)
                                  : Colors.white.withValues(alpha: 0.2),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),

            // Payout Calculation Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF14161E).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.07),
                  width: 1.0,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'If you finish {count} workouts:'
                            .tr(context)
                            .replaceAll('{count}', '$_selectedWorkouts'),
                        style: TextStyle(
                          fontFamily: 'SF Pro Text',
                          fontSize: 13,
                          color: AppTheme.shellMuted,
                        ),
                      ),
                      Text(
                        '+$potentialReward XP (2×)',
                        style: const TextStyle(
                          fontFamily: 'SF Pro Display',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF30D158),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'If you miss the goal:'.tr(context),
                        style: TextStyle(
                          fontFamily: 'SF Pro Text',
                          fontSize: 13,
                          color: AppTheme.shellMuted,
                        ),
                      ),
                      Text(
                        '-$_selectedStake XP',
                        style: const TextStyle(
                          fontFamily: 'SF Pro Display',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFFF453A),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20, color: Colors.white10),
                  Row(
                    children: [
                      const Icon(
                        Icons.psychology_outlined,
                        size: 15,
                        color: Color(0xFF5AC8FA),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Loss aversion boosts habit consistency by over 35%.'
                              .tr(context),
                          style: TextStyle(
                            fontFamily: 'SF Pro Text',
                            fontSize: 11.5,
                            color: AppTheme.shellMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Confirmation Button
            ElevatedButton(
              onPressed: (!canAfford || _isSubmitting)
                  ? null
                  : _handleConfirmWager,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF30D158),
                foregroundColor: Colors.black,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ).withDualContrastFocus(),
              child: _isSubmitting
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Loading'.tr(),
                          color: Colors.black,
                        ),
                      ),
                    )
                  : Text(
                      'Wager {xp} XP on {count} workouts'
                          .tr(context)
                          .replaceAll('{xp}', '$_selectedStake')
                          .replaceAll('{count}', '$_selectedWorkouts'),
                      style: const TextStyle(
                        fontFamily: 'SF Pro Display',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleConfirmWager() async {
    setState(() => _isSubmitting = true);
    final profileService = UserProfileService();
    final ok = await StreakWagerService.instance.placeWager(
      amount: _selectedStake,
      targetWorkouts: _selectedWorkouts,
      profileService: profileService,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (ok) {
      final active = await StreakWagerService.instance.getActiveWager();
      if (active != null) {
        widget.onWagerPlaced?.call(active);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not place wager. Check your XP balance.'.tr(context),
          ),
          backgroundColor: const Color(0xFF1C1C1E),
        ),
      );
    }
  }
}
