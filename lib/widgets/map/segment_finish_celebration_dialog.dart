import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/segment_models.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../cyra/modal_semantics_scope.dart';

class SegmentFinishCelebrationDialog extends StatelessWidget {
  final LiveSegmentDuelState duelState;
  final VoidCallback? onClose;

  const SegmentFinishCelebrationDialog({
    super.key,
    required this.duelState,
    this.onClose,
  });

  static const Color _bgCard = Color(0xFF161618);
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonGold = Color(0xFFFFD700);

  @override
  Widget build(BuildContext context) {
    final isNewPr = duelState.isNewPr;
    final diffSec =
        (duelState.timeElapsed.inSeconds - duelState.segment.prTime.inSeconds);
    final isFaster = diffSec < 0;

    return ModalSemanticsScope(
      label: (isNewPr ? 'NEW PERSONAL BEST!' : 'SEGMENT COMPLETE!').tr(context),
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: _bgCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isNewPr ? _neonGold : _neonCyan,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: (isNewPr ? _neonGold : _neonCyan).withValues(
                  alpha: 0.35,
                ),
                blurRadius: 24,
                spreadRadius: 4,
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Trophy / Medal Badge
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: (isNewPr ? _neonGold : _neonCyan).withValues(
                      alpha: 0.15,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isNewPr ? _neonGold : _neonCyan,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    isNewPr
                        ? Icons.emoji_events_rounded
                        : Icons.sports_score_rounded,
                    color: isNewPr ? _neonGold : _neonCyan,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 14),

                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    (isNewPr ? 'NEW PERSONAL BEST! 🏆' : 'SEGMENT COMPLETE! 🏁')
                        .tr(context),
                    style: TextStyle(
                      color: isNewPr ? _neonGold : Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 4),

                Text(
                  duelState.segment.name,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // Time comparison box
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          Text(
                            'FINISH TIME'.tr(context),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatDuration(duelState.timeElapsed),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        width: 1,
                        height: 36,
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                      Column(
                        children: [
                          Text(
                            'PREVIOUS PR'.tr(context),
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatDuration(duelState.segment.prTime),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Delta badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (isFaster
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444))
                            .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isFaster
                        ? '{sec} seconds faster than your PR!'
                              .tr(context)
                              .replaceAll('{sec}', '${diffSec.abs()}')
                        : '{sec} seconds behind your personal best.'
                              .tr(context)
                              .replaceAll('{sec}', '${diffSec.abs()}'),
                    style: TextStyle(
                      color: isFaster
                          ? const Color(0xFF10B981)
                          : AppTheme.ensureContrastOnTint(
                              const Color(0xFFEF4444),
                              const Color(0xFFEF4444),
                              _bgCard,
                              alpha: 0.15,
                            ),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // XP and reward chip
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _neonGold.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _neonGold.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.bolt_rounded,
                            color: _neonGold,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isNewPr ? '+150 SEGMENT XP' : '+50 SEGMENT XP',
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isNewPr ? _neonGold : _neonCyan,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withDualContrastFocus(),
                    onPressed: () {
                      HapticService.selection();
                      Navigator.of(context).pop();
                      onClose?.call();
                    },
                    child: Text(
                      'CONTINUE RUN'.tr(context),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration d) =>
      RunCyraFormatters.formatDuration(d, padMinutes: false);
}
